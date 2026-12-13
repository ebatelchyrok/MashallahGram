#!/usr/bin/env python3
"""Build verify-profiles from the refreshed fake profiles.

Mirrors Make.py's `generate-verification-profiles` (GenerateProfiles.py),
but runs anywhere with OpenSSL instead of requiring macOS `security`/
`plutil` on the CI runner:

  - DeveloperCertificates.* are replaced with the fork's self-signed cert
    (the identity ImportCertificates installs, so codesign finds a cert
    matching the profile);
  - the stale DER-Encoded-Profile blob is dropped (upstream does the same);
  - the profile is re-signed (CMS, opaque).

With --bundle-id the application-identifier prefix, the iCloud container
ids and the shared application-group id are rewritten to a fork bundle id
(team id stays); entitlements built by Telegram/BUILD already parameterize
on the same values, so profile and binary stay consistent. Without
--bundle-id the source identity is kept.

Dates are NOT touched: sources already carry fresh dates from
tools/refresh-fake-profiles.py. Nothing here needs an Apple chain: the sim
lane proved openssl-signed profiles pass every consumer, and the device
lane targets sideloaders (TrollStore/LiveContainer/SideStore), not the App Store.

Usage:
  python3 tools/make-verify-profiles.py [--bundle-id com.example.Fork --out-dir DIR]
Commits its output (*.mobileprovision); the private key never leaves this
machine. The profiles/ nesting mirrors build-system/fake-codesigning:
Make.py appends '/profiles' to --codesigningInformationPath itself.
"""
import argparse
import datetime
import os
import plistlib
import subprocess
import sys
import tempfile

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC_DIR = os.path.join(REPO_ROOT, "build-system", "fake-codesigning", "profiles")
CERTS_DIR = os.path.join(REPO_ROOT, "build-system", "fake-codesigning", "certs")
DEFAULT_DST_DIR = os.path.join(REPO_ROOT, "build-system", "verify-profiles", "profiles")


def run(*args, **kwargs):
    return subprocess.run(args, check=True, capture_output=True, **kwargs)


ICLOUD_KEYS = [
    "com.apple.developer.icloud-container-identifiers",
    "com.apple.developer.icloud-container-development-container-identifiers",
    "com.apple.developer.ubiquity-container-identifiers",
]

# The shared app-group id is bundle-derived too (Telegram/BUILD emits
# group.<bundle_id>); every source profile carries the single shared group,
# so a plain src->fork prefix swap keeps the subset relation intact.
APP_GROUPS_KEY = "com.apple.security.application-groups"


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--bundle-id", default=None,
                    help="Fork base bundle id (default: keep the source one).")
    ap.add_argument("--out-dir", default=DEFAULT_DST_DIR,
                    help="Destination profiles directory.")
    args = ap.parse_args()
    dst_dir = args.out_dir
    os.makedirs(dst_dir, exist_ok=True)
    profiles = sorted(
        p for p in os.listdir(SRC_DIR) if p.endswith(".mobileprovision")
    )
    if not profiles:
        print("no source profiles in", SRC_DIR)
        return 1

    now = datetime.datetime.now(datetime.timezone.utc).replace(microsecond=0)

    with tempfile.TemporaryDirectory() as tmp:
        p12 = os.path.join(CERTS_DIR, "SelfSigned.p12")
        pem = os.path.join(tmp, "selfsigned.pem")
        # Empty password (see ImportCertificates.py / GenerateProfiles.py);
        # legacy provider reads the old RC2 PBE the p12 uses.
        run(
            "openssl", "pkcs12", "-in", p12, "-passin", "pass:",
            "-nodes", "-legacy", "-provider", "legacy", "-provider",
            "default", "-clcerts", "-out", pem,
        )
        key = os.path.join(tmp, "selfsigned.key")
        crt = os.path.join(tmp, "selfsigned.crt")
        run("openssl", "pkey", "-in", pem, "-out", key)
        run("openssl", "x509", "-in", pem, "-out", crt)
        cert_der = run("openssl", "x509", "-in", crt, "-outform", "DER").stdout

        # Learn the source base bundle id from the main profile, so --bundle-id
        # only has to name the fork base.
        main_raw = run(
            "openssl", "smime", "-inform", "der", "-verify",
            "-noverify", "-in",
            os.path.join(SRC_DIR, "Telegram.mobileprovision"),
        ).stdout
        main_app_id = plistlib.loads(main_raw)["Entitlements"]["application-identifier"]
        # "<team>.<base>[.Suffix...]" -> strip team, keep full dotted bundle.
        src_base = main_app_id.split(".", 1)[1]
        for suffix in (".Share", ".NotificationService", ".NotificationContent",
                       ".BroadcastUpload", ".SiriIntents", ".Widget",
                       ".watchkitapp", ".watchkitapp.watchkitextension"):
            if src_base.endswith(suffix):
                src_base = src_base[: -len(suffix)]
                break
        new_base = args.bundle_id or src_base
        team = main_app_id.split(".", 1)[0]
        if args.bundle_id:
            print("rewriting %s -> %s (team %s kept)" % (src_base, new_base, team))

        for name in profiles:
            src = os.path.join(SRC_DIR, name)
            raw = run(
                "openssl", "smime", "-inform", "der", "-verify",
                "-noverify", "-in", src,
            ).stdout
            plist = plistlib.loads(raw)
            had_der_blob = plist.pop("DER-Encoded-Profile", None) is not None
            plist["DeveloperCertificates"] = [cert_der]

            app_id = plist["Entitlements"]["application-identifier"]
            assert app_id.startswith(team + "." + src_base), (name, app_id)
            if new_base != src_base:
                new_app_id = team + "." + new_base + app_id[len(team + "." + src_base):]
                plist["Entitlements"]["application-identifier"] = new_app_id
                for k in ICLOUD_KEYS:
                    vals = plist["Entitlements"].get(k)
                    if isinstance(vals, list):
                        plist["Entitlements"][k] = [
                            v.replace("iCloud." + src_base, "iCloud." + new_base)
                            if isinstance(v, str) else v for v in vals
                        ]
                groups = plist["Entitlements"].get(APP_GROUPS_KEY)
                if isinstance(groups, list):
                    old_p, new_p = "group." + src_base, "group." + new_base
                    plist["Entitlements"][APP_GROUPS_KEY] = [
                        new_p + v[len(old_p):]
                        if isinstance(v, str) and v.startswith(old_p) else v
                        for v in groups
                    ]

            new_plist = os.path.join(tmp, "new.plist")
            with open(new_plist, "wb") as f:
                plistlib.dump(plist, f)
            dst = os.path.join(dst_dir, name)
            run(
                "openssl", "cms", "-sign", "-in", new_plist,
                "-signer", crt, "-inkey", key,
                "-outform", "DER", "-nodetach", "-binary",
                "-md", "sha256", "-out", dst,
            )
            # Round-trip check BEFORE trusting the output.
            check = plistlib.loads(run(
                "openssl", "smime", "-inform", "der", "-verify",
                "-noverify", "-in", dst,
            ).stdout)
            exp = check["ExpirationDate"]
            if exp.tzinfo is None:
                exp = exp.replace(tzinfo=datetime.timezone.utc)
            assert exp > now, name
            assert check["DeveloperCertificates"][0] == cert_der, name
            assert "DER-Encoded-Profile" not in check, name
            got_app_id = check["Entitlements"]["application-identifier"]
            if new_base != src_base:
                assert got_app_id.startswith(team + "." + new_base), got_app_id
            print(
                "%s: exp %s | app-id %s | aps %s"
                % (name, check["ExpirationDate"].date(), got_app_id,
                   check["Entitlements"].get("aps-environment"))
            )
    print("wrote %d profiles to %s" % (len(profiles), dst_dir))
    return 0


if __name__ == "__main__":
    sys.exit(main())
