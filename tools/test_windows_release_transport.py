import hashlib
import json
import tempfile
import unittest
from pathlib import Path
from types import SimpleNamespace

import windows_release_transport as tr


class PublishTransport(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.top = Path(folder.name)
        self.src = self.top / "source"
        self.src.mkdir()
        self.shards = self.top / "incoming"
        self.dst = self.top / "result"
        self.outputs = self.top / "outputs"
        self.args = SimpleNamespace(version="0.384.0", commit="a" * 40,
                                    exe_sha=hashlib.sha256(b"exe").hexdigest(), outputs=self.outputs)

    def candidate(self, count):
        data = {tr.EXE: b"exe", tr.CORE[0]: b"zip"}
        data.update({f"Crackshot-Windows-x64-from-v0.{383-i}.0.patch": bytes(17+i)
                     for i in range(count)})
        entries = []
        for name, body in data.items():
            (self.src / name).write_bytes(body)
            entries.append({"name": name, "size": len(body), "sha256": hashlib.sha256(body).hexdigest()})
        self.meta = {"version": self.args.version, "commit": self.args.commit, "platform": "windows",
                     "arch": "x86_64", "assets": entries}
        self.dump()
        return data

    def dump(self):
        (self.src / tr.CORE[2]).write_text(json.dumps(self.meta), encoding="utf-8")
        (self.src / tr.CORE[1]).write_text(
            "".join(f"{item['sha256']}  {item['name']}\n" for item in self.meta["assets"]), encoding="ascii")

    def round_trip(self, size):
        expected = self.candidate(size)
        tr.stage(self.src, self.shards, self.args)
        self.assertEqual(self.outputs.read_text().splitlines(),
                         [f"delta_{i}={'true' if i <= size else 'false'}" for i in range(1, 4)])
        tr.assemble(self.shards, self.dst, self.args)
        self.assertEqual({n.name for n in self.dst.iterdir()},
                         (set(expected) - {tr.EXE}) | set(tr.CORE))
        for name in set(expected) - {tr.EXE}:
            self.assertEqual((self.dst / name).read_bytes(), expected[name])
        self.assertEqual((self.dst / tr.CORE[2]).read_bytes(), (self.src / tr.CORE[2]).read_bytes())

    def test_zero_deltas(self):
        self.round_trip(0)

    def test_all_three_deltas(self):
        self.round_trip(3)

    def test_missing_shard(self):
        self.candidate(1)
        tr.stage(self.src, self.shards, self.args)
        (self.shards / (tr.PREFIX+"delta-1")).rename(self.top / "missing")
        with self.assertRaisesRegex(ValueError, "Missing"):
            tr.assemble(self.shards, self.dst, self.args)

    def test_extra_shard(self):
        self.candidate(0)
        tr.stage(self.src, self.shards, self.args)
        (self.shards / (tr.PREFIX+"delta-1")).mkdir()
        with self.assertRaisesRegex(ValueError, "Unexpected artifact"):
            tr.assemble(self.shards, self.dst, self.args)

    def test_duplicate_manifest_name(self):
        self.candidate(1)
        self.meta["assets"].append(self.meta["assets"][-1])
        self.dump()
        with self.assertRaisesRegex(ValueError, "repeated manifest asset"):
            tr.stage(self.src, self.shards, self.args)

    def test_checksums_disagree(self):
        self.candidate(1)
        (self.src / tr.CORE[1]).write_bytes(b"corrupt")
        with self.assertRaisesRegex(ValueError, "Checksums disagree"):
            tr.stage(self.src, self.shards, self.args)

    def test_wrong_commit(self):
        self.candidate(0)
        tr.stage(self.src, self.shards, self.args)
        self.args.commit = "b"*40
        with self.assertRaisesRegex(ValueError, "identity changed"):
            tr.assemble(self.shards, self.dst, self.args)

    def test_corrupt_size(self):
        self.candidate(1)
        tr.stage(self.src, self.shards, self.args)
        delta = next((self.shards / (tr.PREFIX+"delta-1")).iterdir())
        delta.unlink()
        delta.write_bytes(b"bad")
        with self.assertRaisesRegex(ValueError, "incorrectly sized asset"):
            tr.assemble(self.shards, self.dst, self.args)

    def test_reject_symlink(self):
        self.candidate(0)
        tr.stage(self.src, self.shards, self.args)
        core = self.shards / (tr.PREFIX+"core")
        (core / CORE_SAFE_NAME).unlink()
        (core / CORE_SAFE_NAME).symlink_to(self.src / CORE_SAFE_NAME)
        with self.assertRaisesRegex(ValueError, "Unexpected link"):
            tr.assemble(self.shards, self.dst, self.args)


CORE_SAFE_NAME = tr.CORE[0]
if __name__ == "__main__":
    unittest.main()
