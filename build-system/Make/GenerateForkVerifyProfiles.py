#!/usr/bin/env python3
"""Generate fork verification profiles from in-tree signing material.

Pre-merge (dev without PR #14) there is no vendored
build-system/verify-profiles-fork/: the device lane would fail its
`test -f .../Telegram.mobileprovision` check before compiling. This script
materializes that directory at build time from versioned inputs only
(fake-codesigning profiles + SelfSigned.p12); the lane's existing strict
validation (file presence, CMS integrity, application-identifier, expiry)
then runs unchanged -- no check is weakened.

Post-merge the directory is vendored: the script sees
Telegram.mobileprovision and exits without touching anything, so the lane
behaves exactly as on master.

Method (mirrors build-system/Make/GenerateProfiles.py, but macOS-native so
no legacy-PBE openssl is needed): decode each source profile with
`security cms -D`, retarget the application-identifier and every embedded
team/bundle string to the fork identity, refresh UUID/CreationDate/
ExpirationDate, embed the SelfSigned certificate, re-sign with
`security cms -S` via a throwaway keychain.
"""

import argparse
import base64
import datetime
import os
import plistlib
import re
import subprocess
import sys
import tempfile
import uuid

# Bundle suffixes from BuildConfiguration.copy_profiles_from_directory
# mapping ('': main Telegram profile). Longest match wins.
KNOWN_SUFFIXES = (
    '.watchkitapp.watchkitextension',
    '.NotificationContent',
    '.NotificationService',
    '.SiriIntents',
    '.BroadcastUpload',
    '.WidgetRuntime',
    '.watchkitapp',
    '.Widget',
    '.Share',
    '',
)


def run(argv, **kwargs):
    proc = subprocess.run(argv, stdout=subprocess.PIPE,
                           stderr=subprocess.PIPE, **kwargs)
    return proc


def fail(message):
    print('GenerateForkVerifyProfiles: {}'.format(message), file=sys.stderr)
    return 1


def extract_cert_der(p12_path):
    """SelfSigned certificate as DER bytes (empty password)."""
    for legacy in ([], ['-legacy']):
        proc = run(['openssl', 'pkcs12', '-in', p12_path, '-passin', 'pass:',
                    '-nokeys', '-clcerts'] + legacy)
        if proc.returncode == 0 and b'BEGIN CERTIFICATE' in proc.stdout:
            break
    else:
        return None
    match = re.search(rb'-----BEGIN CERTIFICATE-----(.*?)'
                       rb'-----END CERTIFICATE-----', proc.stdout, re.S)
    if not match:
        return None
    return base64.b64decode(match.group(1))


def cert_common_name(cert_der):
    with tempfile.NamedTemporaryFile(suffix='.cer', delete=False) as cert_file:
        cert_file.write(cert_der)
        cert_path = cert_file.name
    try:
        proc = run(['openssl', 'x509', '-in', cert_path, '-noout', '-subject'])
        if proc.returncode != 0:
            return None
        match = re.search(r'CN\s*=\s*([^,/\n]+)', proc.stdout.decode('utf-8'))
        return match.group(1).strip() if match else None
    finally:
        os.unlink(cert_path)


def deep_retarget(node, old_team, old_bundle, new_team, new_bundle):
    # Wildcard profiles are skipped wholesale by the caller; remaining
    # wildcard strings (e.g. group IDs) are retargeted like the rest.
    if isinstance(node, str):
        return node.replace(old_bundle, new_bundle).replace(old_team, new_team)
    if isinstance(node, list):
        return [deep_retarget(item, old_team, old_bundle, new_team, new_bundle)
                for item in node]
    if isinstance(node, dict):
        return {key: deep_retarget(value, old_team, old_bundle,
                                   new_team, new_bundle)
                for key, value in node.items()}
    return node


def setup_keychain(name, password, p12_path):
    run(['security', 'delete-keychain', name])
    steps = [
        ['security', 'create-keychain', '-p', password, name],
        ['security', 'set-keychain-settings', name],
        ['security', 'unlock-keychain', '-p', password, name],
        ['security', 'import', p12_path, '-k', name, '-P', '',
         '-T', '/usr/bin/codesign', '-T', '/usr/bin/security'],
        ['security', 'set-key-partition-list', '-S', 'apple-tool:,apple:',
         '-k', password, name],
    ]
    for step in steps:
        proc = run(step)
        if proc.returncode != 0:
            return False
    existing = run(['security', 'list-keychains', '-d', 'user'])
    # Each keychain path must be a separate argv entry; passing the whole
    # list as one string corrupts the user search list, and deleting the
    # throwaway keychain afterwards leaves codesign unable to find the
    # imported identity (SAM22-release #23: WidgetExtension signing).
    paths = [line.strip().strip('"') for line in
             existing.stdout.decode('utf-8').splitlines() if line.strip()]
    run(['security', 'list-keychains', '-d', 'user', '-s', name] + paths)
    return paths


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--source', default='build-system/fake-codesigning/profiles')
    parser.add_argument('--destination', default='build-system/verify-profiles-fork/profiles')
    parser.add_argument('--certs-path', default='build-system/fake-codesigning/certs')
    parser.add_argument('--team-id', required=True)
    parser.add_argument('--bundle-id', required=True)
    parser.add_argument('--validity-days', type=int, default=1095)
    args = parser.parse_args()

    sentinel = os.path.join(args.destination, 'Telegram.mobileprovision')
    if os.path.exists(sentinel):
        print('GenerateForkVerifyProfiles: {} present, reusing vendored profiles'.format(sentinel))
        return 0

    if not os.path.isdir(args.source):
        return fail('source profiles dir missing: {}'.format(args.source))
    p12_path = os.path.join(args.certs_path, 'SelfSigned.p12')
    if not os.path.exists(p12_path):
        return fail('SelfSigned.p12 missing: {}'.format(p12_path))

    cert_der = extract_cert_der(p12_path)
    if cert_der is None:
        return fail('cannot extract certificate from {}'.format(p12_path))
    identity = cert_common_name(cert_der)
    if not identity:
        return fail('cannot read CN from SelfSigned certificate')

    keychain = 'fork-verify-{}.keychain'.format(os.getpid())
    keychain_password = uuid.uuid4().hex
    saved_keychains = setup_keychain(keychain, keychain_password, p12_path)
    if saved_keychains is False:
        return fail('keychain setup failed')
    try:
        now = datetime.datetime.now(datetime.timezone.utc)
        expiry = now + datetime.timedelta(days=args.validity_days)
        os.makedirs(args.destination, exist_ok=True)
        seen_app_ids = set()
        written = 0
        for file_name in sorted(os.listdir(args.source)):
            if not file_name.endswith('.mobileprovision'):
                continue
            source_path = os.path.join(args.source, file_name)
            decoded = run(['security', 'cms', '-D', '-i', source_path])
            if decoded.returncode != 0:
                return fail('cannot decode {}'.format(source_path))
            profile = plistlib.loads(decoded.stdout)
            try:
                app_id = profile['Entitlements']['application-identifier']
            except KeyError:
                return fail('{} has no application-identifier'.format(source_path))
            if '*' in app_id:
                print('GenerateForkVerifyProfiles: skipping wildcard {}'.format(source_path))
                continue
            old_team = app_id.split('.')[0]
            suffix = next(s for s in KNOWN_SUFFIXES if app_id.endswith(s) or s == '')
            old_bundle = app_id[len(old_team) + 1:len(app_id) - len(suffix)] if suffix else app_id[len(old_team) + 1:]
            new_app_id = args.team_id + '.' + args.bundle_id + suffix
            profile = deep_retarget(profile, old_team, old_bundle, args.team_id, args.bundle_id)
            profile['Entitlements']['application-identifier'] = new_app_id
            # Extensions (BroadcastUpload, Share, Widget, ...) legitimately
            # have no aps-environment in the source profiles; only the main
            # app needs it. Add production instead of failing the lane
            # (SAM22-release #21 died here on BroadcastUpload).
            profile['Entitlements'].setdefault('aps-environment', 'production')
            profile.pop('DER-Encoded-Profile', None)
            profile['UUID'] = str(uuid.uuid4()).upper()
            profile['CreationDate'] = now
            profile['ExpirationDate'] = expiry
            profile['DeveloperCertificates'] = [cert_der]
            with tempfile.NamedTemporaryFile(suffix='.plist', delete=False) as plist_file:
                plistlib.dump(profile, plist_file)
                plist_path = plist_file.name
            try:
                dest_path = os.path.join(args.destination, file_name)
                signed = run(['security', 'cms', '-S', '-k', keychain,
                              '-N', identity, '-i', plist_path, '-o', dest_path])
                if signed.returncode != 0 or not os.path.exists(dest_path):
                    return fail('cannot sign {}'.format(dest_path))
            finally:
                os.unlink(plist_path)
            if new_app_id in seen_app_ids:
                print('GenerateForkVerifyProfiles: warning: duplicate {}'.format(new_app_id))
            seen_app_ids.add(new_app_id)
            written += 1
        if not os.path.exists(sentinel):
            return fail('Telegram.mobileprovision was not produced')
        print('GenerateForkVerifyProfiles: wrote {} profiles to {} (e.g. {} -> {}, exp {})'.format(
            written, args.destination, 'Telegram.mobileprovision',
            args.team_id + '.' + args.bundle_id, expiry.date().isoformat()))
        return 0
    finally:
        # Restore the original search list before deleting the throwaway
        # keychain so later signing steps still see the login keychain.
        if saved_keychains:
            run(['security', 'list-keychains', '-d', 'user', '-s']
                + saved_keychains)
        run(['security', 'delete-keychain', keychain])


if __name__ == '__main__':
    sys.exit(main())
