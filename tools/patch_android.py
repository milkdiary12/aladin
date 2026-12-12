"""Run after `flutter create` to configure the generated Android project for ALADIN+."""
import glob
import re

# 1. Manifest: permissions, WhatsApp visibility, app name.
mf = "android/app/src/main/AndroidManifest.xml"
s = open(mf, encoding="utf-8").read()
perms = (
    '    <uses-permission android:name="android.permission.INTERNET"/>\n'
    '    <uses-permission android:name="android.permission.USE_BIOMETRIC"/>\n'
)
if "USE_BIOMETRIC" not in s:
    s = re.sub(r"(<manifest[^>]*>)", r"\1\n" + perms, s, count=1)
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
s = re.sub(r'android:label="[^"]*"', 'android:label="ALADIN+"', s, count=1)
open(mf, "w", encoding="utf-8").write(s)

# 2. MainActivity must extend FlutterFragmentActivity for local_auth (fingerprint).
for path in glob.glob("android/app/src/main/kotlin/**/MainActivity.kt", recursive=True):
    first = open(path, encoding="utf-8").readline().strip()
    open(path, "w", encoding="utf-8").write(
        first + "\n\nimport io.flutter.embedding.android.FlutterFragmentActivity\n\nclass MainActivity : FlutterFragmentActivity()\n"
    )

# 3. minSdk 23 (secure storage and biometrics) and compileSdk 35 (newer plugins need it).
for gradle in glob.glob("android/app/build.gradle*"):
    g = open(gradle, encoding="utf-8").read()
    g = g.replace("flutter.minSdkVersion", "23")
    g = g.replace("flutter.compileSdkVersion", "35")
    open(gradle, "w", encoding="utf-8").write(g)

# 4. Old plugin modules (for example printing) compile against SDK 30 and miss the lStar attribute.
#    Force every plugin module to compile against SDK 35.
FORCE = """subprojects {
    afterEvaluate { project ->
        if (project.hasProperty('android') && project.name != 'app') {
            project.android.compileSdkVersion 35
        }
    }
}

"""
for root in ("android/build.gradle", "android/build.gradle.kts"):
    try:
        rg = open(root, encoding="utf-8").read()
    except FileNotFoundError:
        continue
    if root.endswith(".gradle") and "compileSdkVersion 35" not in rg:
        open(root, "w", encoding="utf-8").write(FORCE + rg)

print("Android project patched for ALADIN+")
