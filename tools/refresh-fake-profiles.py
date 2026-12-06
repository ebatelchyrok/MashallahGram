#!/usr/bin/env python3
"""Refresh build-system/fake-codesigning profiles after expiry.

Context: the *.mobileprovision files are copies of real (match) profiles
bound to the upstream identity (C67CF9S4VU.ph.telegra.Telegraph). They
expire yearly; the last batch expired 2026-10-30 and upstream has not
refreshed them. Without fresh dates the sim lane fails in
rules_apple's plisttool: provisioning profile ExpirationDate ... is in
the past.

Why re-signing with our own key is safe for the sim lane (verified
against pinned rules_apple 485016eb + Make.py):
  - Make.py BuildConfiguration.py uses `openssl smime -verify -noverify`
    (integrity only, no chain check);
  - provisioning_profile_tool extracts with `security cms -D` (decode
    only) falling back to openssl -noverify;
  - plisttool only checks ExpirationDate < now;
  - for simulator targets rules_apple codesigns ad-hoc and never embeds
    the provisioning profile (codesigning_support.bzl: ad-hoc identity
    for non-device, profile embedded only for device signing).
So no Apple signature chain is verified anywhere on this path. The
signer key is ephemeral and is NOT committed.

Usage: python3 tools/refresh-fake-profiles.py [--valid-days 825]
Then commit the refreshed profiles, push, and Re-run workflow SAM22-sim.
"""
import argparse
import datetime
import os
import plistlib
import subprocess
import sys
import tempfile

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PROFILES_DIR = os.path.join(REPO_ROOT, "build-system", "fake-codesigning", "profiles")


def run(*args, **kwargs):
    return subprocess.run(args, check=True, capture_output=True, **kwargs)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--valid-days", type=int, default=825)
    args = ap.parse_args()

    profiles = sorted(
        p for p in os.listdir(PROFILES_DIR) if p.endswith(".mobileprovision")
    )
    if not profiles:
        print("no profiles found in", PROFILES_DIR)
        return 1

    now = datetime.datetime.now(datetime.timezone.utc).replace(microsecond=0)
    new_exp = now + datetime.timedelta(days=args.valid_days)

    with tempfile.TemporaryDirectory() as tmp:
        key = os.path.join(tmp, "fake.key")
        crt = os.path.join(tmp, "fake.crt")
        run(
            "openssl", "req", "-x509", "-newkey", "rsa:2048",
            "-keyout", key, "-out", crt, "-days", str(args.valid_days + 30),
            "-nodes", "-subj", "/CN=MashallahGram Fake Codesigning/OU=FAKE/C=US",
        )
        for name in profiles:
            path = os.path.join(PROFILES_DIR, name)
            raw = run(
                "openssl", "smime", "-inform", "der", "-verify",
                "-noverify", "-in", path,
            ).stdout
            plist = plistlib.loads(raw)
            old_exp = plist.get("ExpirationDate")
            plist["CreationDate"] = now
            plist["ExpirationDate"] = new_exp
            new_plist = os.path.join(tmp, "new.plist")
            with open(new_plist, "wb") as f:
                plistlib.dump(plist, f)
            new_profile = os.path.join(tmp, "new.mobileprovision")
            run(
                "openssl", "cms", "-sign", "-in", new_plist,
                "-signer", crt, "-inkey", key,
                "-outform", "DER", "-nodetach", "-binary",
                "-md", "sha256", "-out", new_profile,
            )
            # round-trip check with a fresh decode BEFORE replacing
            check = run(
                "openssl", "smime", "-inform", "der", "-verify",
                "-noverify", "-in", new_profile,
            ).stdout
            d = plistlib.loads(check)
            exp = d["ExpirationDate"]
            if exp.tzinfo is None:
                exp = exp.replace(tzinfo=datetime.timezone.utc)
            assert exp > now, "fresh profile already expired?!"
            with open(path, "wb") as f:
                f.write(open(new_profile, "rb").read())
            print(
                "%s: %s -> %s | app-id %s | aps %s"
                % (
                    name,
                    old_exp,
                    d["ExpirationDate"],
                    d["Entitlements"].get("application-identifier"),
                    d["Entitlements"].get("aps-environment"),
                )
            )
    print("refreshed %d profiles, valid until %s" % (len(profiles), new_exp.date()))
    return 0


if __name__ == "__main__":
    sys.exit(main())
