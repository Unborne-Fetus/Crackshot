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

    def test_non_list_response(self):
        for invalid in (None, {}, "bad", 7):
            with self.subTest(invalid=invalid):
                self.assertEqual(delta_bases("v0.225.0", invalid), [])

    def test_malformed_rows_do_not_hide_valid_release(self):
        valid = release("v0.220.0")
        for invalid in (None, 7, "bad", {"tag_name": None}, {"tag_name": 224},
                        {**release("v0.224.0"), "assets": None},
                        {**release("v0.224.0"), "assets": [None, 7, "bad"]},
                        {**release("v0.224.0"), "draft": None},
                        {**release("v0.224.0"), "prerelease": None}):
            with self.subTest(invalid=invalid):
                self.assertEqual(delta_bases("v0.225.0", [invalid, valid]),
                                 [("v0.220.0", "sha256:" + "a" * 64)])

    def test_non_string_digest_is_ignored(self):
        invalid = release("v0.224.0", digest=7)
        self.assertEqual(delta_bases("v0.225.0", [invalid]), [])

    def test_conflicting_digests_exclude_tag_regardless_of_order(self):
        first = release("v0.224.0")
        second = release("v0.224.0", digest="sha256:" + "b" * 64)
        valid = release("v0.223.0")
        for rows in ([first, second, valid], [second, first, valid]):
            with self.subTest(rows=rows):
                self.assertEqual(delta_bases("v0.225.0", rows), [("v0.223.0", "sha256:" + "a" * 64)])

    def test_identical_digests_still_deduplicate(self):
        row = release("v0.224.0")
        self.assertEqual(delta_bases("v0.225.0", [row, row]), [("v0.224.0", "sha256:" + "a" * 64)])

    def test_conflicting_assets_in_one_release_exclude_tag(self):
        row = release("v0.224.0")
        row["assets"] += release("v0.224.0", digest="sha256:" + "b" * 64)["assets"]
        self.assertEqual(delta_bases("v0.225.0", [row]), [])


if __name__ == "__main__":
    unittest.main()
