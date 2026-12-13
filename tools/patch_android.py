"""Patch the generated Flutter Android project for stable ALADIN+ release signing."""
import glob
import os
import re
from pathlib import Path

variant = os.environ.get("ALADIN_VARIANT", "release").strip().lower()
if variant not in {"release", "test"}:
    raise SystemExit("ALADIN_VARIANT must be 'release' or 'test'")
application_id = "com.aditya.aladinplus" + (".test" if variant == "test" else "")
app_label = "ALADIN+ Test" if variant == "test" else "ALADIN+"

required = ("ALADIN_KEYSTORE_PATH", "ALADIN_KEYSTORE_PASSWORD", "ALADIN_KEY_ALIAS", "ALADIN_KEY_PASSWORD")
missing = [name for name in required if not os.environ.get(name)]
if missing:
    raise SystemExit("Missing required release-signing environment variables: " + ", ".join(missing))
if not Path(os.environ["ALADIN_KEYSTORE_PATH"]).is_file():
    raise SystemExit("Configured ALADIN_KEYSTORE_PATH does not exist")

mf = Path("android/app/src/main/AndroidManifest.xml")
s = mf.read_text(encoding="utf-8")
perms = (
    '    <uses-permission android:name="android.permission.INTERNET"/>\n'
    '    <uses-permission android:name="android.permission.USE_BIOMETRIC"/>\n'
)
if "USE_BIOMETRIC" not in s:
    s = re.sub(r"(<manifest[^>]*>)", lambda m: m.group(1) + "\n" + perms, s, count=1)
whatsapp = (
    '        <package android:name="com.whatsapp"/>\n'
    '        <package android:name="com.whatsapp.w4b"/>\n'
    '        <intent><action android:name="android.intent.action.VIEW"/><data android:scheme="whatsapp"/></intent>\n'
)
if "com.whatsapp" not in s:
    if "<queries>" in s:
        s = s.replace("<queries>", "<queries>\n" + whatsapp, 1)
    else:
        s = s.replace("<application", "<queries>\n" + whatsapp + "    </queries>\n    <application", 1)
s = re.sub(r'android:label="[^"]*"', f'android:label="{app_label}"', s, count=1)
if 'android:allowBackup=' in s:
    s = re.sub(r'android:allowBackup="[^"]*"', 'android:allowBackup="false"', s, count=1)
else:
    s = s.replace("<application", '<application android:allowBackup="false"', 1)
for attr, value in (
    ("android:fullBackupContent", "@xml/aladin_backup_rules"),
    ("android:dataExtractionRules", "@xml/aladin_data_extraction_rules"),
):
    if re.search(re.escape(attr) + r'="[^"]*"', s):
        s = re.sub(re.escape(attr) + r'="[^"]*"', f'{attr}="{value}"', s, count=1)
    else:
        s = s.replace("<application", f'<application {attr}="{value}"', 1)
mf.write_text(s, encoding="utf-8")

xml_dir = Path("android/app/src/main/res/xml")
xml_dir.mkdir(parents=True, exist_ok=True)
(xml_dir / "aladin_backup_rules.xml").write_text(
    '<?xml version="1.0" encoding="utf-8"?>\n'
    '<full-backup-content>\n'
    '    <exclude domain="root" path="."/>\n'
    '    <exclude domain="file" path="."/>\n'
    '    <exclude domain="database" path="."/>\n'
    '    <exclude domain="sharedpref" path="."/>\n'
    '</full-backup-content>\n', encoding="utf-8")
(xml_dir / "aladin_data_extraction_rules.xml").write_text(
    '<?xml version="1.0" encoding="utf-8"?>\n'
    '<data-extraction-rules>\n'
    '    <cloud-backup>\n'
    '        <exclude domain="root" path="."/>\n'
    '        <exclude domain="file" path="."/>\n'
    '        <exclude domain="database" path="."/>\n'
    '        <exclude domain="sharedpref" path="."/>\n'
    '    </cloud-backup>\n'
    '    <device-transfer>\n'
    '        <exclude domain="root" path="."/>\n'
    '        <exclude domain="file" path="."/>\n'
    '        <exclude domain="database" path="."/>\n'
    '        <exclude domain="sharedpref" path="."/>\n'
    '    </device-transfer>\n'
    '</data-extraction-rules>\n', encoding="utf-8")

for path in glob.glob("android/app/src/main/kotlin/**/MainActivity.kt", recursive=True):
    lines = Path(path).read_text(encoding="utf-8").splitlines()
    package_line = lines[0] if lines and lines[0].startswith("package ") else ""
    Path(path).write_text(
        (package_line + "\n\n" if package_line else "")
        + "import io.flutter.embedding.android.FlutterFragmentActivity\n\n"
        + "class MainActivity : FlutterFragmentActivity()\n", encoding="utf-8")

gradle_paths = glob.glob("android/app/build.gradle")
if not gradle_paths:
    raise SystemExit("Expected generated android/app/build.gradle was not found")
for gradle in gradle_paths:
    g = Path(gradle).read_text(encoding="utf-8")
    g = g.replace("flutter.minSdkVersion", "23").replace("flutter.compileSdkVersion", "35")
    g, count = re.subn(r"applicationId\s*=\s*['\"][^'\"]+['\"]",
                       f'applicationId = "{application_id}"', g, count=1)
    if count != 1:
        raise SystemExit("Could not safely locate applicationId in generated Gradle file")
    signing_block = """signingConfigs {
        release {
            storeFile file(System.getenv("ALADIN_KEYSTORE_PATH"))
            storePassword System.getenv("ALADIN_KEYSTORE_PASSWORD")
            keyAlias System.getenv("ALADIN_KEY_ALIAS")
            keyPassword System.getenv("ALADIN_KEY_PASSWORD")
        }
    }

"""
    if "signingConfigs {" not in g:
        if "buildTypes {" not in g:
            raise SystemExit("Could not safely locate buildTypes in generated Gradle file")
        g = g.replace("buildTypes {", signing_block + "buildTypes {", 1)
    match = re.search(r"buildTypes\s*\{\s*release\s*\{(?P<body>.*?)\n\s*\}", g, re.S)
    if not match:
        raise SystemExit("Could not safely locate release buildType block")
    body = re.sub(r"signingConfig\s*=\s*signingConfigs\.debug",
                  "signingConfig = signingConfigs.release", match.group("body"))
    if "signingConfig" not in body:
        body += "\n            signingConfig = signingConfigs.release"
    g = g[:match.start("body")] + body + g[match.end("body"):]
    Path(gradle).write_text(g, encoding="utf-8")

force = """subprojects {
    afterEvaluate { project ->
        if (project.hasProperty('android') && project.name != 'app') {
            project.android.compileSdkVersion 35
        }
    }
}

"""
for root in ("android/build.gradle", "android/build.gradle.kts"):
    try:
        rg = Path(root).read_text(encoding="utf-8")
    except FileNotFoundError:
        continue
    if root.endswith(".gradle") and "compileSdkVersion 35" not in rg:
        Path(root).write_text(force + rg, encoding="utf-8")
print(f"Android project patched: variant={variant}, applicationId={application_id}, stable release signing enabled")
