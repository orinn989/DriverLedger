#!/usr/bin/env python3
"""Pull a verified static release from the project's HTTPS publishing channel.

This service has no SSH/GitHub credentials and never handles personal ledger data.
Only switch current after every file is verified and the source manifest is stable.
"""
import hashlib
import json
import os
from pathlib import Path, PurePosixPath
import re
import shutil
import tempfile
import urllib.request
import uuid

SOURCE = 'https://orinn989.github.io/DriverLedger/'
BASE = '/DriverLedger/'
LIMIT = 20 * 1024 * 1024


class SameSourceRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, request, fp, code, message, headers, newurl):
        if not newurl.startswith(SOURCE):
            raise ValueError('Unexpected source redirect')
        return super().redirect_request(request, fp, code, message, headers, newurl)


def fetch(name, limit):
    request = urllib.request.Request(SOURCE + name, headers={
        'User-Agent': 'DriverLedger-VPS/1', 'Cache-Control': 'no-cache',
    })
    with urllib.request.build_opener(SameSourceRedirect()).open(request, timeout=30) as response:
        data = response.read(limit + 1)
    if len(data) > limit:
        raise ValueError('Release exceeds download limit')
    return data


def parse_manifest(raw):
    value = json.loads(raw)
    if value.get('schema') != 1 or value.get('base') != BASE:
        raise ValueError('Unsupported deployment manifest')
    files = value.get('files')
    if not isinstance(files, list) or not 1 <= len(files) <= 100:
        raise ValueError('Invalid file count')
    seen, total = set(), 0
    for item in files:
        name, digest, size = item['path'], item['sha256'], item['size']
        if not isinstance(name, str) or not re.fullmatch(r'[A-Za-z0-9_./-]+', name):
            raise ValueError('Invalid release path')
        parts = PurePosixPath(name).parts
        if name.startswith('/') or any(p in ('.', '..') for p in name.split('/')) or not parts or name in seen:
            raise ValueError('Unsafe or duplicate release path')
        if not re.fullmatch(r'[a-f0-9]{64}', digest) or type(size) is not int or not 0 <= size <= LIMIT:
            raise ValueError('Invalid release checksum or size')
        seen.add(name)
        total += size
    if total > LIMIT or not {'index.html', 'sw.js', 'manifest.webmanifest', 'icon.png'} <= seen:
        raise ValueError('Incomplete or oversized release')
    if 'deployment.json' in seen:
        raise ValueError('Recursive manifest')
    content = BASE + '\n' + ''.join(f"{i['path']}\0{i['sha256']}\0{i['size']}\n" for i in files)
    expected = hashlib.sha256(content.encode()).hexdigest()
    if value.get('release') != expected:
        raise ValueError('Manifest release identity does not match its files')
    return value


def link(root, name, target):
    temporary = root / f'.{name}-{uuid.uuid4().hex}'
    temporary.symlink_to(target)
    try:
        os.replace(temporary, root / name)
    finally:
        temporary.unlink(missing_ok=True)


def update(root=Path('/srv/driverledger'), download=fetch):
    root = Path(root).resolve()
    releases = root / 'releases'
    releases.mkdir(parents=True, exist_ok=True)
    current = root / 'current'
    if current.exists() and not current.is_symlink():
        raise ValueError('Current release must be a symlink; refusing to overwrite a directory')
    old = current.resolve() if current.is_symlink() else None
    if old and (old.parent != releases or not old.is_dir()):
        raise ValueError('Current release is outside the deployment directory')
    raw = download('deployment.json', 65536)
    manifest = parse_manifest(raw)
    release = releases / manifest['release']
    if old == release:
        print('Release unchanged:', manifest['release'])
        return False
    stage = Path(tempfile.mkdtemp(prefix='.incoming-', dir=releases))
    try:
        stage.chmod(0o755)
        payload = stage / 'DriverLedger'
        payload.mkdir(mode=0o755)
        for item in manifest['files']:
            data = download(item['path'], item['size'])
            if len(data) != item['size'] or hashlib.sha256(data).hexdigest() != item['sha256']:
                raise ValueError('Release file does not match manifest')
            destination = payload / item['path']
            destination.parent.mkdir(parents=True, exist_ok=True, mode=0o755)
            destination.write_bytes(data)
            destination.chmod(0o644)
        if download('deployment.json', 65536) != raw:
            raise ValueError('Source changed during download; retry on next timer run')
        (payload / 'deployment.json').write_bytes(raw)
        (payload / 'deployment.json').chmod(0o644)
        if release.exists():
            # A previous staged release is immutable. Never trust a partial/tampered copy.
            for item in manifest['files']:
                existing = release / 'DriverLedger' / item['path']
                if existing.is_symlink() or hashlib.sha256(existing.read_bytes()).hexdigest() != item['sha256']:
                    raise ValueError('Existing release was modified')
        else:
            os.rename(stage, release)
        if old:
            link(root, 'previous', old.relative_to(root))
        link(root, 'current', release.relative_to(root))
        print('Activated release:', manifest['release'])
        return True
    finally:
        if stage.exists():
            if stage.resolve().parent != releases or not stage.name.startswith('.incoming-'):
                raise ValueError('Unsafe staging cleanup path')
            shutil.rmtree(stage)


if __name__ == '__main__':
    update()
