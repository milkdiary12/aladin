"""Check the output of `apksigner verify --verbose --print-certs <apk>`.

Usage: python3 tools/check_apk_signature.py <apksigner-output-file> <expected SHA-256 fingerprint>

Fails (non-zero exit) on: signature not verified, no or several signers, a debug certificate,
an empty expected fingerprint, or any mismatch. The fingerprint is public, so it is printed.
"""
import re
import sys


def norm(fp):
    return re.sub(r"[^0-9A-Fa-f]", "", fp or "").upper()


def check(output, expected):
    lines = [l.strip() for l in output.splitlines()]
    if not lines or lines[0] != "Verifies":
        return "apksigner did not report 'Verifies'"
    if not any(re.match(r"Verified using v[23]\S* scheme .*: true", l) for l in lines):
        return "APK is not verified with the v2 or v3 signature scheme"
    if "Number of signers: 1" not in lines:
        return "expected exactly one signer"
    dn = next((l for l in lines if l.startswith("Signer #1 certificate DN:")), "")
    if not dn:
        return "signer certificate DN not found"
    if "android debug" in dn.lower():
        return "APK is signed with the Android debug certificate"
    m = next((re.match(r"Signer #1 certificate SHA-256 digest: *([0-9A-Fa-f]+)\s*$", l) for l in lines
              if l.startswith("Signer #1 certificate SHA-256 digest:")), None)
    actual = norm(m.group(1)) if m else ""
    if len(actual) != 64:
        return "signer SHA-256 fingerprint not found in apksigner output"
    want = norm(expected)
    if not want:
        return "expected fingerprint (ALADIN_EXPECTED_CERT_SHA256) is empty"
    if len(want) != 64:
        return "expected fingerprint is not a SHA-256 value"
    if actual != want:
        return f"signing certificate mismatch: APK={actual} expected={want}"
    return None


if __name__ == "__main__":
    if len(sys.argv) != 3:
        raise SystemExit("usage: check_apk_signature.py <apksigner-output-file> <expected-sha256>")
    text = open(sys.argv[1], encoding="utf-8", errors="replace").read()
    problem = check(text, sys.argv[2])
    if problem:
        raise SystemExit("check_apk_signature: FAILED: " + problem)
    print("Signing certificate SHA-256 matches the expected fingerprint: " + norm(sys.argv[2]))
