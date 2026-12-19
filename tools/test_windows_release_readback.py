"""Fast checks of release read-back without a runner, network, game or simulation."""

import hashlib
import json
import unittest

from windows_release_readback import verify


SHA = "a" * 40


def fixture(draft=False, brand=True, current=True):
    exe = {"size": 20, "sha256": "b" * 64}
    pck = {"size": 30, "sha256": "c" * 64}
    manifest = {"commit": SHA, "channel": "windows-smoke-tested", "stable_number": 12,
                "build_number": 11, "build_run_id": 321,
                "files": {"NextRound.exe": exe, "NextRound.pck": pck}}
    raw_assets = [("NextRound.exe", exe), ("NextRound.pck", pck)]
    if brand:
        manifest["brand_assets"] = True
        raw_assets.extend([("From-FACEIT-to-Legend.exe", exe), ("From-FACEIT-to-Legend.pck", pck)])
    if brand and current:
        manifest["ecs_assets"] = True
        raw_assets.extend([("ESPORTS-CAREER-SIMULATOR.exe", exe), ("ESPORTS-CAREER-SIMULATOR.pck", pck)])
    raw = json.dumps(manifest).encode()
    raw_assets.append(("manifest.json", {"size": len(raw), "sha256": hashlib.sha256(raw).hexdigest()}))
    release = {"tag_name": "nr-game-" + SHA, "draft": draft, "prerelease": False,
               "assets": [{"name": n, "size": a["size"], "digest": "sha256:" + a["sha256"],
                           "state": "uploaded"} for n, a in raw_assets]}
    return release, raw


class StableReadback(unittest.TestCase):
    def test_exact_fresh_and_immutable_assets(self):
        for draft in (False, True):
            release, raw = fixture(draft)
            self.assertEqual(verify(release, raw, SHA, draft, 12, 321)["stable_number"], 12)
        release, raw = fixture(current=False)
        self.assertEqual(verify(release, raw, SHA)["stable_number"], 12)
        with self.assertRaisesRegex(ValueError, "Missing ECS assets"):
            verify(release, raw, SHA, number=12)
        release, raw = fixture(brand=False)
        self.assertEqual(verify(release, raw, SHA)["stable_number"], 12)
        with self.assertRaisesRegex(ValueError, "current brand assets"):
            verify(release, raw, SHA, number=12)

    def test_damaged_uploads_never_advance(self):
        for name in ("NextRound.exe", "NextRound.pck", "From-FACEIT-to-Legend.pck",
                     "ESPORTS-CAREER-SIMULATOR.exe", "ESPORTS-CAREER-SIMULATOR.pck", "manifest.json"):
            for key, value in (("digest", None), ("size", -1), ("state", "new")):
                with self.subTest(asset=name, field=key):
                    release, raw = fixture()
                    next(a for a in release["assets"] if a["name"] == name)[key] = value
                    with self.assertRaisesRegex(ValueError, name):
                        verify(release, raw, SHA)

    def test_mismatch_and_unexpected_visibility(self):
        release, raw = fixture()
        with self.assertRaisesRegex(ValueError, "Stable number mismatch"):
            verify(release, raw, SHA, number=13)
        with self.assertRaisesRegex(ValueError, "source run mismatch"):
            verify(release, raw, SHA, run=322)
        with self.assertRaisesRegex(ValueError, "release visibility"):
            verify(release, raw, SHA, draft=True)
        with self.assertRaisesRegex(ValueError, "tag/commit mismatch"):
            verify(release, raw, "b" * 40)
        manifest = json.loads(raw)
        manifest["channel"] = "untested"
        with self.assertRaisesRegex(ValueError, "Stable channel"):
            verify(release, json.dumps(manifest).encode(), SHA)


if __name__ == "__main__":
    unittest.main()
