import hashlib
import json
from pathlib import Path
import tempfile
import unittest
from update import BASE, parse_manifest, update


def fixture(version=b'one'):
    data = {'index.html': version, 'sw.js': b'worker', 'manifest.webmanifest': b'{}', 'icon.png': b'PNG'}
    files = [dict(path=k, size=len(v), sha256=hashlib.sha256(v).hexdigest()) for k, v in sorted(data.items())]
    content = BASE + '\n' + ''.join(f"{i['path']}\0{i['sha256']}\0{i['size']}\n" for i in files)
    raw = json.dumps(dict(schema=1, base=BASE, release=hashlib.sha256(content.encode()).hexdigest(), files=files)).encode()
    data['deployment.json'] = raw
    return data


class DeploymentTests(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory(prefix='driverledger-deploy-test-')
        self.root = Path(self.temporary.name).resolve()

    def tearDown(self):
        self.temporary.cleanup()

    def deploy(self, data):
        return update(self.root, lambda name, limit: data[name])

    def test_first_install_no_change_and_previous_release(self):
        first = fixture()
        self.assertTrue(self.deploy(first))
        old = (self.root / 'current').resolve()
        self.assertFalse(self.deploy(first))
        self.assertTrue(self.deploy(fixture(b'two')))
        self.assertEqual((self.root / 'previous').resolve(), old)
        self.assertEqual((self.root / 'current/DriverLedger/index.html').read_bytes(), b'two')

    def test_partial_or_corrupt_download_keeps_live_release(self):
        self.deploy(fixture())
        old = (self.root / 'current').resolve()
        broken = fixture(b'two')
        broken['index.html'] = b'tampered'
        with self.assertRaises(ValueError): self.deploy(broken)
        self.assertEqual((self.root / 'current').resolve(), old)
        self.assertFalse(list((self.root / 'releases').glob('.incoming-*')))
        del broken['index.html']
        with self.assertRaises(KeyError): self.deploy(broken)
        self.assertEqual((self.root / 'current').resolve(), old)

    def test_rejects_traversal_duplicate_and_external_paths(self):
        for name in ['../escape', '/etc/passwd', 'assets/../../escape', 'https://elsewhere/x', 'a//b', 'a\\b']:
            value = json.loads(fixture()['deployment.json'])
            value['files'][0]['path'] = name
            with self.assertRaises(ValueError): parse_manifest(json.dumps(value))
        value = json.loads(fixture()['deployment.json'])
        value['files'].append(value['files'][0])
        with self.assertRaises(ValueError): parse_manifest(json.dumps(value))

    def test_rejects_wrong_base_identity_and_missing_shell(self):
        for field, value in [('base', '/other/'), ('release', '0' * 64), ('schema', 99), ('files', [])]:
            manifest = json.loads(fixture()['deployment.json']); manifest[field] = value
            with self.assertRaises(ValueError): parse_manifest(json.dumps(manifest))

    def test_refuses_unrelated_current_directory(self):
        (self.root / 'current').mkdir()
        marker = self.root / 'current/preserve.txt'; marker.write_text('keep')
        with self.assertRaises(ValueError): self.deploy(fixture())
        self.assertEqual(marker.read_text(), 'keep')

    def test_source_publication_race_does_not_activate_partial_version(self):
        self.deploy(fixture())
        old = (self.root / 'current').resolve()
        data = fixture(b'two'); reads = 0
        def changing(name, limit):
            nonlocal reads
            if name == 'deployment.json':
                reads += 1
                if reads == 2: return fixture(b'three')[name]
            return data[name]
        with self.assertRaises(ValueError): update(self.root, changing)
        self.assertEqual((self.root / 'current').resolve(), old)


if __name__ == '__main__': unittest.main()
