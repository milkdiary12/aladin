"""Post-build checks for the ALADIN+ APK: merged manifest, backup rules, application id.

Usage (from the project root, after `flutter build apk --release`):
  python3 tools/verify_manifest.py --variant test|release [--apk build/app/outputs/flutter-apk/app-release.apk]

Exits non-zero on the first failed assertion, so the workflow stops before uploading anything.
"""
import argparse
import glob
import os
import re
import subprocess
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

PROD_ID = "com.aditya.aladin_plus"
IDS = {"release": PROD_ID, "test": PROD_ID + ".test"}
LABELS = {"release": "ALADIN+", "test": "ALADIN+ Test"}
NS = "{http://schemas.android.com/apk/res/android}"
DOMAINS = {"root", "file", "database", "sharedpref"}
REQUIRED_PERMISSIONS = ("android.permission.INTERNET", "android.permission.USE_BIOMETRIC")
# Added to the merged manifest by AndroidX (androidx.biometric, androidx.core); not by this project.
ALLOWED_EXTRA_PERMISSIONS = ("android.permission.USE_FINGERPRINT",)
DYNAMIC_RECEIVER = ".DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION"


def fail(msg):
    raise SystemExit("verify_manifest: FAILED: " + msg)


def find_merged_manifest(project="."):
    """Locate the release merged manifest (location differs between AGP versions)."""
    base = Path(project) / "build" / "app" / "intermediates"
    cands = []
    for sub in ("merged_manifests", "packaged_manifests", "merged_manifest"):
        cands += [Path(p) for p in glob.glob(str(base / sub / "**" / "AndroidManifest.xml"), recursive=True)]
    cands = [p for p in cands if "release" in str(p.relative_to(base)).lower()
             and not any(x in str(p).lower() for x in ("debug", "profile"))]
    if not cands:
        fail(f"no release merged manifest found under {base}")
    return max(cands, key=lambda p: p.stat().st_mtime)


def allowed_permissions(variant):
    """Exact allowlist: required + known AndroidX extras + this variant's own receiver permission."""
    return set(REQUIRED_PERMISSIONS) | set(ALLOWED_EXTRA_PERMISSIONS) | {IDS[variant] + DYNAMIC_RECEIVER}


def find_merger_report(project="."):
    base = Path(project) / "build" / "app" / "outputs" / "logs"
    found = [Path(p) for p in glob.glob(str(base / "manifest-merger-release-report.txt"))]
    return found[0] if found else None


def permission_origin(report_text, name):
    """Where the manifest merger says a permission came from (best effort).

    The merger report lists each merged element as '<tag>#<name>' followed by 'ADDED from ...' and
    'MERGED from ...' lines. Returns a short text, never raises.
    """
    if not report_text:
        return "origin unavailable (manifest merger report not found)"
    lines = report_text.splitlines()
    for i, line in enumerate(lines):
        if line.strip().endswith("#" + name) and re.match(r"^(uses-permission(-sdk-23)?|permission)#", line.strip()):
            origins = []
            for nxt in lines[i + 1:i + 12]:
                t = nxt.strip()
                if re.match(r"^(ADDED|MERGED|IMPLIED) from ", t):
                    origins.append(t)
                elif t and not nxt.startswith(("\t", " ")):
                    break
            return "; ".join(origins) if origins else "origin not listed in the merger report"
    return "origin not listed in the merger report"


def check_permissions(root, variant, report_text=None):
    """Required permissions must be present; anything outside the allowlist fails the build."""
    used = {e.get(NS + "name") for tag in ("uses-permission", "uses-permission-sdk-23", "uses-permission-sdk-m")
            for e in root.findall(tag)}
    declared = {e.get(NS + "name") for e in root.findall("permission")}
    for p in REQUIRED_PERMISSIONS:
        if p not in used:
            fail(f"permission {p} missing from the merged manifest")
    allowed = allowed_permissions(variant)
    unexpected = sorted((used | declared) - allowed - {None})
    if unexpected or None in (used | declared):
        lines = [f"  {p}  <- {permission_origin(report_text, p)}" for p in unexpected]
        if None in (used | declared):
            lines.append("  (a permission element without a name)")
        fail("unexpected permissions in the merged manifest (not auto-allowed):\n" + "\n".join(lines))
    return sorted(used)


def check_merged_manifest(path, variant, report_text=None):
    root = ET.parse(path).getroot()
    app = root.find("application")
    if app is None:
        fail("merged manifest has no <application>")
    expect = {"allowBackup": "false",
              "fullBackupContent": "@xml/aladin_backup_rules",
              "dataExtractionRules": "@xml/aladin_data_extraction_rules",
              "label": LABELS[variant]}
    for name, value in expect.items():
        got = app.get(NS + name)
        if got != value:
            fail(f"merged manifest android:{name} is {got!r}, expected {value!r}")
    if app.get(NS + "debuggable") == "true":
        fail("release APK is marked debuggable")
    perms = check_permissions(root, variant, report_text)
    other = LABELS["release" if variant == "test" else "test"]
    if app.get(NS + "label") == other:
        fail("launcher label belongs to the other variant")
    return sorted(perms)


def check_rule_files(project="."):
    xml_dir = Path(project) / "android" / "app" / "src" / "main" / "res" / "xml"

    def excluded(el):
        if el.findall("include"):
            fail(f"{el.tag}: <include> entries are not allowed in the backup rules")
        found = {e.get("domain") for e in el.findall("exclude") if e.get("path") == "."}
        if found != DOMAINS:
            fail(f"{el.tag}: must exclude {sorted(DOMAINS)}, found {sorted(found)}")

    p = xml_dir / "aladin_backup_rules.xml"
    if not p.is_file():
        fail("aladin_backup_rules.xml is missing")
    r = ET.parse(p).getroot()
    if r.tag != "full-backup-content":
        fail("aladin_backup_rules.xml has the wrong root element")
    excluded(r)

    p = xml_dir / "aladin_data_extraction_rules.xml"
    if not p.is_file():
        fail("aladin_data_extraction_rules.xml is missing")
    r = ET.parse(p).getroot()
    if r.tag != "data-extraction-rules":
        fail("aladin_data_extraction_rules.xml has the wrong root element")
    if sorted(c.tag for c in r) != ["cloud-backup", "device-transfer"]:
        fail("data extraction rules must contain exactly cloud-backup and device-transfer")
    for c in r:
        excluded(c)


def check_gradle(project, variant):
    text = (Path(project) / "android" / "app" / "build.gradle").read_text(encoding="utf-8")
    ns = re.search(r'\bnamespace\s*=?\s*"([^"]+)"', text)
    aid = re.search(r'\bapplicationId\s*=?\s*"([^"]+)"', text)
    if not ns or ns.group(1) != PROD_ID:
        fail(f"namespace must stay {PROD_ID}")
    if not aid or aid.group(1) != IDS[variant]:
        fail(f"applicationId must be {IDS[variant]} for the {variant} variant")


def find_tool(name):
    home = os.environ.get("ANDROID_HOME") or os.environ.get("ANDROID_SDK_ROOT") or ""
    found = sorted(glob.glob(os.path.join(home, "build-tools", "*", name)),
                   key=lambda p: [int(x) if x.isdigit() else 0 for x in re.split(r"[.\-]", p.split(os.sep)[-2])])
    if not found:
        fail(f"{name} not found under ANDROID_HOME/build-tools")
    return found[-1]


def check_apk(apk, variant):
    """Ground truth from the built APK itself: package id, label, version code."""
    out = subprocess.run([find_tool("aapt2"), "dump", "badging", apk], capture_output=True, text=True)
    if out.returncode != 0:
        fail("aapt2 could not read the APK: " + out.stderr.strip()[:200])
    pkg = re.search(r"package: name='([^']+)' versionCode='(\d+)'", out.stdout)
    label = re.search(r"application-label:'([^']*)'", out.stdout)
    if not pkg or pkg.group(1) != IDS[variant]:
        fail(f"APK package is {pkg.group(1) if pkg else None!r}, expected {IDS[variant]!r}")
    if not label or label.group(1) != LABELS[variant]:
        fail(f"APK label is {label.group(1) if label else None!r}, expected {LABELS[variant]!r}")
    return pkg.group(1), int(pkg.group(2)), label.group(1)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--variant", required=True, choices=sorted(IDS))
    ap.add_argument("--project", default=".")
    ap.add_argument("--apk")
    ap.add_argument("--manifest", help="merged manifest path (default: auto-detect)")
    a = ap.parse_args()
    check_gradle(a.project, a.variant)
    check_rule_files(a.project)
    path = Path(a.manifest) if a.manifest else find_merged_manifest(a.project)
    report = find_merger_report(a.project)
    report_text = report.read_text(encoding="utf-8", errors="replace") if report else None
    perms = check_merged_manifest(path, a.variant, report_text)
    print(f"merged manifest : {path}")
    print("manifest checks : allowBackup=false, backup rules referenced, label, no debuggable flag")
    print("rule files      : present and valid, all domains excluded for backup and device transfer")
    print(f"permissions     : {', '.join(p.rsplit('.', 1)[-1] for p in perms)} (all within the allowlist)")
    print(f"merger report   : {report if report else 'not found (permission origins unavailable)'}")
    if a.apk:
        pkg, code, label = check_apk(a.apk, a.variant)
        print(f"APK             : package={pkg} versionCode={code} label={label!r}")
    print("OK")


if __name__ == "__main__":
    main()
