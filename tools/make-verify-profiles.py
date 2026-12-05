#!/usr/bin/env python3
"""Build build-system/verify-profiles/ from the refreshed fake profiles.

Mirrors Make.py's `generate-verification-profiles` (GenerateProfiles.py),
but runs anywhere with OpenSSL instead of requiring macOS `security`/
`plutil` on the CI runner:

  - DeveloperCertificates.* are replaced with the fork's self-signed cert
    (the identity ImportCertificates installs, so codesign finds a cert
    matching the profile);
  - the stale DER-Encoded-Profile blob is dropped (upstream does the same);
  - the profile is re-signed (CMS, opaque).

Dates are NOT touched: sources already carry fresh dates from
tools/refresh-fake-profiles.py. Nothing here needs an Apple chain: the sim
lane proved openssl-signed profiles pass every consumer, and the device
lane targets sideloaders (TrollStore/LiveContainer), not the App Store.

Usage: python3 tools/make-verify-profiles.py
Commits its output (build-system/verify-profiles/profiles/*.mobileprovision);
the private key never leaves this machine. The profiles/ nesting mirrors
build-system/fake-codesigning: Make.py appends '/profiles' to
--codesigningInformationPath itself.
"""
import datetime
import os
import plistlib
import subprocess
import sys
import tempfile

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC_DIR = os.path.join(REPO_ROOT, "build-system", "fake-codesigning", "profiles")
CERTS_DIR = os.path.join(REPO_ROOT, "build-system", "fake-codesigning", "certs")
DST_DIR = os.path.join(REPO_ROOT, "build-system", "verify-profiles", "profiles")


def run(*args, **kwargs):
    return subprocess.run(args, check=True, capture_output=True, **kwargs)


def main():
    os.makedirs(DST_DIR, exist_ok=True)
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

        for name in profiles:
            src = os.path.join(SRC_DIR, name)
            raw = run(
                "openssl", "smime", "-inform", "der", "-verify",
                "-noverify", "-in", src,
            ).stdout
            plist = plistlib.loads(raw)
            had_der_blob = plist.pop("DER-Encoded-Profile", None) is not None
            plist["DeveloperCertificates"] = [cert_der]

            new_plist = os.path.join(tmp, "new.plist")
            with open(new_plist, "wb") as f:
                plistlib.dump(plist, f)
            dst = os.path.join(DST_DIR, name)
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
            app_id = check["Entitlements"]["application-identifier"]
            print(
                "%s: exp %s | app-id %s | aps %s | cert-swapped, der-blob-dropped=%s"
                % (name, check["ExpirationDate"].date(), app_id,
                   check["Entitlements"].get("aps-environment"),
                   had_der_blob)
            )
    print("wrote %d profiles to %s" % (len(profiles), DST_DIR))
    return 0


if __name__ == "__main__":
    sys.exit(main())
