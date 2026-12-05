import unittest
from windows_release_policy import delta_bases, latest_flag, version


def release(tag, *, draft=False, prerelease=False, digest=None, state="uploaded", name="Crackshot-Windows-x64.exe"):
    return {"tag_name": tag, "draft": draft, "prerelease": prerelease,
            "assets": [{"name": name, "state": state, "digest": digest or "sha256:" + "a" * 64}]}


class ReleasePolicyTests(unittest.TestCase):
    def test_new_version_promotes(self):
        self.assertEqual(latest_flag("v0.225.0", "v0.224.0"), "--latest")

    def test_late_version_does_not_downgrade_latest(self):
        self.assertEqual(latest_flag("v0.224.0", "v0.225.0"), "--latest=false")

    def test_equal_version_does_not_promote(self):
        self.assertEqual(latest_flag("v0.225.0", "v0.225.0"), "--latest=false")

    def test_numeric_comparison(self):
        self.assertGreater(version("v1.0.0"), version("v0.999.99"))
        self.assertGreater(version("v0.100.0"), version("v0.99.9"))

    def test_invalid_tags_fail_closed(self):
        for tag in ("v0.01.0", "latest", "v0.1.0-rc1", "0.1.0", "v0.1.0\n"):
            with self.subTest(tag=tag), self.assertRaises(ValueError):
                version(tag)

    def test_delta_bases_are_forward_only_and_bounded(self):
        rows = [release(f"v0.{i}.0") for i in (220, 222, 224, 221, 225, 226, 223)]
        rows.append(release("v0.224.0"))
        self.assertEqual([tag for tag, _ in delta_bases("v0.225.0", rows)],
                         ["v0.224.0", "v0.223.0", "v0.222.0"])

    def test_unverified_assets_and_nonfinal_releases_are_excluded(self):
        rows = [release("v0.224.0", draft=True), release("v0.223.0", prerelease=True),
                release("v0.222.0", digest="invalid"), release("v0.221.0", state="new"),
                release("v0.220.0", name="unrelated.exe"), release("v0.219.0-rc1"),
                release("v0.218.0")]
        self.assertEqual([tag for tag, _ in delta_bases("v0.225.0", rows)], ["v0.218.0"])

    def test_no_older_bases(self):
        self.assertEqual(delta_bases("v0.224.0", [release("v0.225.0")]), [])


if __name__ == "__main__":
    unittest.main()
