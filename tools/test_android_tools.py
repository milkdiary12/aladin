"""Tests for tools/patch_android.py, verify_manifest.py and check_apk_signature.py.

They run against copies of the real Flutter 3.27.4 template files (tools/fixtures) and need
no Flutter, no Android SDK and no secrets. Run: python3 -m unittest discover -s tools -p "test_*.py"
"""
import os
import re
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

TOOLS = Path(__file__).resolve().parent
FIX = TOOLS / "fixtures" / "flutter_3_27_4"
sys.path.insert(0, str(TOOLS))
import check_apk_signature as sig  # noqa: E402
import verify_manifest as vm  # noqa: E402

PASSWORD_MARKER = "super-secret-value-123"


class PatchBase(unittest.TestCase):
    def setUp(self):
        self.tmp = Path(tempfile.mkdtemp())
        a = self.tmp / "android"
        (a / "app/src/main/kotlin/com/aditya/aladin_plus").mkdir(parents=True)
        shutil.copy(FIX / "app_build.gradle", a / "app/build.gradle")
        shutil.copy(FIX / "root_build.gradle", a / "build.gradle")
        shutil.copy(FIX / "AndroidManifest.xml", a / "app/src/main/AndroidManifest.xml")
        shutil.copy(FIX / "MainActivity.kt", a / "app/src/main/kotlin/com/aditya/aladin_plus/MainActivity.kt")
        self.ks = self.tmp / "dummy.p12"
        self.ks.write_text("not a real keystore")

    def tearDown(self):
        shutil.rmtree(self.tmp, ignore_errors=True)

    def run_patch(self, variant="test", **env_over):
        env = {k: v for k, v in os.environ.items() if not k.startswith("ALADIN_")}
        env.update({"ALADIN_VARIANT": variant, "ALADIN_KEYSTORE_PATH": str(self.ks),
                    "ALADIN_KEYSTORE_PASSWORD": PASSWORD_MARKER})
        env.update(env_over)
        for k in [k for k, v in env.items() if v is None]:
            del env[k]
        return subprocess.run([sys.executable, str(TOOLS / "patch_android.py")], cwd=self.tmp,
                              env=env, capture_output=True, text=True)

    def gradle(self):
        return (self.tmp / "android/app/build.gradle").read_text()


class PatchScript(PatchBase):
    def test_test_variant_has_isolated_id_and_unchanged_namespace(self):
        r = self.run_patch("test")
        self.assertEqual(r.returncode, 0, r.stderr)
        g = self.gradle()
        self.assertIn('namespace = "com.aditya.aladin_plus"', g)
        self.assertIn('applicationId = "com.aditya.aladin_plus.test"', g)
        vm.check_gradle(self.tmp, "test")

    def test_release_variant_keeps_production_id(self):
        r = self.run_patch("release")
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertIn('applicationId = "com.aditya.aladin_plus"', self.gradle())
        vm.check_gradle(self.tmp, "release")

    def test_release_block_uses_release_signing_only(self):
        self.assertEqual(self.run_patch().returncode, 0)
        g = self.gradle()
        self.assertNotRegex(g, r"signingConfigs\s*\.\s*debug")
        self.assertEqual(re.findall(r"signingConfig\s*=\s*signingConfigs\.(\w+)", g), ["release"])
        self.assertIn('storeType = "pkcs12"', g)
        self.assertIn("Missing signing environment variable", g)

    def test_main_activity_package_unchanged(self):
        self.assertEqual(self.run_patch().returncode, 0)
        kt = (self.tmp / "android/app/src/main/kotlin/com/aditya/aladin_plus/MainActivity.kt").read_text()
        self.assertTrue(kt.startswith("package com.aditya.aladin_plus\n"))
        self.assertIn("FlutterFragmentActivity", kt)

    def test_works_without_equals_signs(self):
        g = self.tmp / "android/app/build.gradle"
        t = g.read_text()
        t = t.replace('applicationId = "', 'applicationId "').replace("signingConfig = signingConfigs.debug",
                                                                      "signingConfig signingConfigs.debug")
        g.write_text(t)
        r = self.run_patch("test")
        self.assertEqual(r.returncode, 0, r.stderr)
        out = self.gradle()
        self.assertIn('applicationId "com.aditya.aladin_plus.test"', out)
        self.assertNotRegex(out, r"signingConfigs\s*\.\s*debug")
        self.assertEqual(re.findall(r"signingConfig\s*=?\s*signingConfigs\.(\w+)", out), ["release"])

    def test_release_block_without_signing_line_gets_one(self):
        g = self.tmp / "android/app/build.gradle"
        g.write_text(g.read_text().replace("signingConfig = signingConfigs.debug", ""))
        self.assertEqual(self.run_patch().returncode, 0)
        self.assertEqual(re.findall(r"signingConfig\s*=?\s*signingConfigs\.(\w+)", self.gradle()), ["release"])

    def test_commented_debug_reference_is_ignored(self):
        g = self.tmp / "android/app/build.gradle"
        g.write_text(g.read_text().replace("// TODO: Add your own signing config",
                                           "// signingConfig = signingConfigs.debug  (old)\n            // TODO"))
        self.assertEqual(self.run_patch().returncode, 0)

    def test_fails_when_debug_signing_is_set_in_default_config(self):
        g = self.tmp / "android/app/build.gradle"
        g.write_text(g.read_text().replace("versionName = flutter.versionName",
                                           "versionName = flutter.versionName\n        signingConfig = signingConfigs.debug"))
        r = self.run_patch()
        self.assertNotEqual(r.returncode, 0)

    def test_fails_when_namespace_differs(self):
        g = self.tmp / "android/app/build.gradle"
        g.write_text(g.read_text().replace('namespace = "com.aditya.aladin_plus"', 'namespace = "com.other.app"'))
        self.assertNotEqual(self.run_patch().returncode, 0)

    def test_fails_when_application_id_missing(self):
        g = self.tmp / "android/app/build.gradle"
        g.write_text(re.sub(r"applicationId\s*=\s*\"[^\"]+\"", "", g.read_text()))
        self.assertNotEqual(self.run_patch().returncode, 0)

    def test_fails_when_signing_configs_already_exist(self):
        g = self.tmp / "android/app/build.gradle"
        g.write_text(g.read_text().replace("buildTypes {", "signingConfigs { }\n    buildTypes {"))
        self.assertNotEqual(self.run_patch().returncode, 0)

    def test_fails_without_keystore_or_with_bad_variant(self):
        self.assertNotEqual(self.run_patch(ALADIN_KEYSTORE_PATH=None).returncode, 0)
        self.assertNotEqual(self.run_patch(ALADIN_KEYSTORE_PATH=str(self.tmp / "missing.p12")).returncode, 0)
        self.assertNotEqual(self.run_patch("staging").returncode, 0)

    def test_log_never_contains_secrets(self):
        r = self.run_patch()
        self.assertEqual(r.returncode, 0)
        self.assertNotIn(PASSWORD_MARKER, r.stdout + r.stderr)
        self.assertIn("applicationId", r.stdout)
        self.assertIn("signingConfigs.release", r.stdout)

    def test_braces_in_strings_and_comments_do_not_confuse_matching(self):
        g = self.tmp / "android/app/build.gradle"
        g.write_text(g.read_text().replace("// TODO: Add your own signing config for the release build.",
                                           '// } tricky { brace\n            println("} { ${\'}\'}")'))
        r = self.run_patch()
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertEqual(re.findall(r"signingConfig\s*=\s*signingConfigs\.(\w+)", self.gradle()), ["release"])


class MergedManifestBase(PatchBase):
    def patched(self, variant="test"):
        self.assertEqual(self.run_patch(variant).returncode, 0)
        merged = self.tmp / "build/app/intermediates/merged_manifests/release/AndroidManifest.xml"
        merged.parent.mkdir(parents=True)
        shutil.copy(self.tmp / "android/app/src/main/AndroidManifest.xml", merged)
        return merged


class ManifestAndRules(MergedManifestBase):

    def test_source_manifest_and_merged_manifest_pass(self):
        merged = self.patched("test")
        self.assertEqual(vm.find_merged_manifest(self.tmp), merged)
        vm.check_rule_files(self.tmp)
        perms = vm.check_merged_manifest(merged, "test")
        self.assertIn("android.permission.INTERNET", perms)

    def test_test_label_is_rejected_for_release(self):
        merged = self.patched("test")
        vm.check_merged_manifest(merged, "test")
        with self.assertRaises(SystemExit):
            vm.check_merged_manifest(merged, "release")

    def test_release_label_is_rejected_for_test(self):
        merged = self.patched("release")
        vm.check_merged_manifest(merged, "release")
        with self.assertRaises(SystemExit):
            vm.check_merged_manifest(merged, "test")

    def test_wrong_backup_attributes_fail(self):
        merged = self.patched("test")
        for old, new in (('android:allowBackup="false"', 'android:allowBackup="true"'),
                         ("@xml/aladin_backup_rules", "@xml/other"),
                         ("@xml/aladin_data_extraction_rules", "@xml/other")):
            text = merged.read_text()
            merged.write_text(text.replace(old, new))
            with self.assertRaises(SystemExit):
                vm.check_merged_manifest(merged, "test")
            merged.write_text(text)

    def test_missing_or_weak_rule_files_fail(self):
        self.patched("test")
        rules = self.tmp / "android/app/src/main/res/xml/aladin_backup_rules.xml"
        text = rules.read_text()
        rules.write_text(text.replace('<exclude domain="sharedpref" path="."/>', ""))
        with self.assertRaises(SystemExit):
            vm.check_rule_files(self.tmp)
        rules.write_text(text.replace("</full-backup-content>", '<include domain="sharedpref" path="."/></full-backup-content>'))
        with self.assertRaises(SystemExit):
            vm.check_rule_files(self.tmp)
        rules.unlink()
        with self.assertRaises(SystemExit):
            vm.check_rule_files(self.tmp)

    def test_no_merged_manifest_fails(self):
        with self.assertRaises(SystemExit):
            vm.find_merged_manifest(self.tmp)

    def test_queries_and_permissions_survive(self):
        self.patched("test")
        text = (self.tmp / "android/app/src/main/AndroidManifest.xml").read_text()
        self.assertIn("com.whatsapp.w4b", text)
        self.assertIn("PROCESS_TEXT", text)
        self.assertIn("USE_BIOMETRIC", text)


class PermissionAllowlist(MergedManifestBase):
    """Explicit permission allowlist. Origin parsing uses a sample merger report written from memory
    (not genuine AGP output), so the origin text is best effort and not verified."""

    SAMPLE_REPORT = (
        "-- Merging decision tree log ---\n"
        "uses-permission#android.permission.READ_CONTACTS\n"
        "ADDED from /home/runner/.pub-cache/hosted/pub.dev/some_plugin-1.0.0/android/src/main/AndroidManifest.xml:5:5-70\n"
        "\tMERGED from [:some_plugin] /build/some_plugin/intermediates/AndroidManifest.xml:7:5-72\n"
        "uses-permission#android.permission.INTERNET\n"
        "ADDED from /home/runner/work/android/app/src/main/AndroidManifest.xml:3:5-67\n")

    def merged_with(self, variant, extra_xml):
        merged = self.patched(variant)
        merged.write_text(merged.read_text().replace("</manifest>", extra_xml + "\n</manifest>"))
        return merged

    def message(self, merged, variant, report=None):
        with self.assertRaises(SystemExit) as cm:
            vm.check_merged_manifest(merged, variant, report)
        return str(cm.exception)

    def perm(self, name):
        return f'<uses-permission android:name="{name}"/>'

    def test_known_extras_are_allowed_with_the_exact_variant_permission(self):
        for variant in ("test", "release"):
            shutil.rmtree(self.tmp / "build", ignore_errors=True)
            merged = self.merged_with(variant, self.perm("android.permission.USE_FINGERPRINT") + "\n" +
                                      self.perm(f"{vm.IDS[variant]}.DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION"))
            self.assertIn("android.permission.USE_FINGERPRINT", vm.check_merged_manifest(merged, variant))
            self.setUp_clean()

    def setUp_clean(self):
        shutil.rmtree(self.tmp / "android", ignore_errors=True)
        a = self.tmp / "android"
        (a / "app/src/main/kotlin/com/aditya/aladin_plus").mkdir(parents=True)
        shutil.copy(FIX / "app_build.gradle", a / "app/build.gradle")
        shutil.copy(FIX / "root_build.gradle", a / "build.gradle")
        shutil.copy(FIX / "AndroidManifest.xml", a / "app/src/main/AndroidManifest.xml")
        shutil.copy(FIX / "MainActivity.kt", a / "app/src/main/kotlin/com/aditya/aladin_plus/MainActivity.kt")

    def test_other_variants_receiver_permission_is_rejected(self):
        merged = self.merged_with("test", self.perm(vm.IDS["release"] + vm.DYNAMIC_RECEIVER))
        self.assertIn(vm.IDS["release"] + vm.DYNAMIC_RECEIVER, self.message(merged, "test"))

    def test_unknown_permission_is_rejected_and_named(self):
        merged = self.merged_with("test", self.perm("android.permission.READ_CONTACTS"))
        msg = self.message(merged, "test")
        self.assertIn("android.permission.READ_CONTACTS", msg)
        self.assertIn("not auto-allowed", msg)

    def test_sdk23_and_declared_permissions_are_checked_too(self):
        merged = self.merged_with("test", '<uses-permission-sdk-23 android:name="android.permission.CAMERA"/>')
        self.assertIn("android.permission.CAMERA", self.message(merged, "test"))
        shutil.rmtree(self.tmp / "build")
        self.setUp_clean()
        merged = self.merged_with("test", '<permission android:name="com.evil.PERM" android:protectionLevel="normal"/>')
        self.assertIn("com.evil.PERM", self.message(merged, "test"))

    def test_nameless_permission_is_rejected(self):
        merged = self.merged_with("test", "<uses-permission/>")
        self.assertIn("without a name", self.message(merged, "test"))

    def test_missing_required_permission_still_fails(self):
        merged = self.patched("test")
        merged.write_text(merged.read_text().replace(self.perm("android.permission.USE_BIOMETRIC"), ""))
        self.assertIn("USE_BIOMETRIC", self.message(merged, "test"))

    def test_origin_is_reported_when_a_merger_report_exists(self):
        merged = self.merged_with("test", self.perm("android.permission.READ_CONTACTS"))
        msg = self.message(merged, "test", self.SAMPLE_REPORT)
        self.assertIn("some_plugin", msg)
        self.assertIn("ADDED from", msg)

    def test_origin_unavailable_without_report(self):
        merged = self.merged_with("test", self.perm("android.permission.READ_CONTACTS"))
        self.assertIn("origin unavailable", self.message(merged, "test", None))

    def test_unknown_permission_never_becomes_allowed_by_itself(self):
        self.assertEqual(vm.allowed_permissions("test") & {"android.permission.READ_CONTACTS"}, set())
        self.assertNotIn(vm.IDS["release"] + vm.DYNAMIC_RECEIVER, vm.allowed_permissions("test"))


FP = "1F:9F:15:6B:F8:D2:F1:89:96:4E:D8:DA:22:09:97:42:B3:52:A2:A2:10:A7:82:C5:92:E8:1D:00:DB:3C:79:32"


def apksigner_out(dn="CN=ALADIN Release, O=Aditya", fp=FP, first="Verifies", signers=1, v2="true"):
    return (f"{first}\nVerified using v1 scheme (JAR signing): true\n"
            f"Verified using v2 scheme (APK Signature Scheme v2): {v2}\n"
            "Verified using v3 scheme (APK Signature Scheme v3): false\n"
            f"Number of signers: {signers}\n"
            f"Signer #1 certificate DN: {dn}\n"
            f"Signer #1 certificate SHA-256 digest: {fp.replace(':', '').lower()}\n"
            "Signer #1 certificate SHA-1 digest: 0000\nSigner #1 certificate MD5 digest: 0000\n")


class SignatureCheck(unittest.TestCase):
    def test_matching_fingerprint_passes_in_any_format(self):
        self.assertIsNone(sig.check(apksigner_out(), FP))
        self.assertIsNone(sig.check(apksigner_out(), FP.replace(":", "").lower()))

    def test_mismatch_fails(self):
        other = FP[:-2] + "33"
        self.assertIn("mismatch", sig.check(apksigner_out(), other))

    def test_empty_or_malformed_expected_fails(self):
        self.assertIn("empty", sig.check(apksigner_out(), ""))
        self.assertIn("empty", sig.check(apksigner_out(), "  "))
        self.assertIn("not a SHA-256", sig.check(apksigner_out(), "AA:BB"))

    def test_debug_certificate_fails_even_if_fingerprint_matches(self):
        out = apksigner_out(dn="C=US, O=Android, CN=Android Debug")
        self.assertIn("debug", sig.check(out, FP))

    def test_unverified_or_odd_signer_output_fails(self):
        self.assertIsNotNone(sig.check(apksigner_out(first="DOES NOT VERIFY"), FP))
        self.assertIsNotNone(sig.check(apksigner_out(v2="false"), FP))
        self.assertIsNotNone(sig.check(apksigner_out(signers=2), FP))
        self.assertIsNotNone(sig.check("", FP))
        self.assertIsNotNone(sig.check(apksigner_out(fp="AA:BB"), FP))


if __name__ == "__main__":
    unittest.main()
