import unittest
from unittest.mock import patch
import release_recovery as r
from test_game_recovery_policy import GameRecoveryPolicy

SHA = "a"*40
REPO = "example/game"

def game_release():
    return {"tag_name": "nr-game-" + SHA, "assets": [
        {"name": name, "state": "uploaded", "size": 100}
        for name in ("NextRound.exe", "NextRound.pck", "manifest.json")]}

def run(number=1, status="completed", conclusion="failure", attempt=1, event="push"):
    return {"id":number,"run_number":number,"status":status,"conclusion":conclusion,
            "run_attempt":attempt,"head_sha":SHA,"head_branch":"main",
            "head_repository":{"full_name":REPO},"event":event,
            "created_at":"2026-01-02T00:00:00Z","updated_at":"2026-01-01T00:00:00Z"}

class Recovery(unittest.TestCase):
    def setUp(self):
        self.repo = patch.object(r,"REPO",REPO)
        self.repo.start()
        self.addCleanup(self.repo.stop)

    def test_published_no_duplicate(self):
        with patch.object(r,"published_launcher",return_value=SHA), patch.object(r,"same_launcher",return_value=True), patch.object(r,"dispatch") as dispatch:
            r.launcher()
            dispatch.assert_not_called()

    def test_active_no_duplicate(self):
        with patch.object(r,"published_launcher",return_value=""), patch.object(r,"same_launcher",return_value=False), patch.object(r,"runs",return_value=[run(status="queued")]), patch.object(r,"dispatch") as dispatch:
            r.launcher()
            dispatch.assert_not_called()

    def test_game_recovery_dispatch_uses_both_runners(self):
        with patch.object(r, "gh") as gh:
            r.dispatch(r.GAME)
            gh.assert_called_once_with("workflow", "run", r.GAME, "--ref", "main", "--repo", REPO, "-f", "export_runner=both", "-f", "automatic_request=true")

    def test_launcher_recovery_dispatch_uses_both_runners(self):
        with patch.object(r, "gh") as gh:
            r.dispatch(r.LAUNCHER)
            gh.assert_called_once_with("workflow", "run", r.LAUNCHER, "--ref", "main", "--repo", REPO, "-f", "export_runner=both")

    def test_incomplete_game_release_not_current(self):
        release = game_release()
        self.assertEqual(r.published_game(release), SHA)
        release["assets"][1]["state"] = "new"
        self.assertEqual(r.published_game(release), "")
        release["assets"][1]["state"] = "uploaded"
        release["assets"][1]["size"] = 0
        self.assertEqual(r.published_game(release), "")
        release["assets"].pop()
        self.assertEqual(r.published_game(release), "")

    def test_failed_retry_once(self):
        with patch.object(r,"api",return_value=run()), patch.object(r,"gh") as gh:
            r.retry(run())
            gh.assert_called_once_with("run","rerun","1","--failed","--repo",REPO)
            gh.reset_mock()
            r.retry(run(attempt=2))
            gh.assert_not_called()

    def test_cancelled_retry(self):
        row = run(conclusion="cancelled")
        with patch.object(r,"api",return_value=row), patch.object(r,"gh") as gh:
            r.retry(row)
            gh.assert_called_once_with("run","rerun","1","--repo",REPO)

    def test_manifest_not_release_notes(self):
        release = {"body":"Build: "+SHA, "assets":[
            {"name":"NextRoundLauncher.exe","state":"uploaded","size":100,"digest":"sha256:"+"b"*64},
            {"name":"launcher-manifest.json","state":"uploaded","size":330}]}
        manifest = {"commit":SHA,"size":100,"sha256":"b"*64,
                    "number":3,"attempt":1,"tag":"nr-launcher-build-3-1"}
        immutable = {"assets":[dict(release["assets"][0])]}
        import json
        with patch.object(r,"release",side_effect=lambda path: immutable if path.endswith(manifest["tag"]) else release), patch.object(r,"local_commit",return_value=True), patch.object(r,"gh",return_value=json.dumps(manifest)):
            self.assertEqual(r.published_launcher(),SHA)
            release["assets"][0]["size"]=101
            self.assertEqual(r.published_launcher(),"")
            release["assets"][0]["size"]=100
            immutable["assets"][0]["digest"]="sha256:"+"c"*64
            self.assertEqual(r.published_launcher(),"")
            immutable["assets"][0]["digest"]="sha256:"+"b"*64
            immutable["assets"][0]["state"]="new"
            self.assertEqual(r.published_launcher(),"")
            immutable["assets"][0]["state"]="uploaded"
            self.assertEqual(r.published_launcher(),SHA)

    def test_compressed_payload_metadata(self):
        self.assertTrue(r.asset_matches({"state":"uploaded","size":50,"digest":"sha256:"+"b"*64},50,"b"*64))
        self.assertFalse(r.asset_matches({"state":"uploaded","size":50},50,"z"*64))
        self.assertFalse(r.asset_matches({"state":"uploaded","size":0},0,"b"*64))

    def test_failed_duplicate_does_not_repeat_successful_build(self):
        good = run(conclusion="success")
        failed = run(number=2)
        with patch.object(r,"runs",side_effect=[[failed,good],[good]]), patch.object(r,"release",return_value=game_release()), patch.object(r,"ancestor",return_value=True), patch.object(r,"same_game",return_value=True), patch.object(r.subprocess,"check_output",return_value=SHA+"\n"), patch.object(r,"dispatch") as dispatch, patch.object(r,"retry") as retry:
            r.stable()
            dispatch.assert_not_called()
            retry.assert_not_called()

    def test_missing_launcher_dispatch(self):
        with patch.object(r,"published_launcher",return_value=""), patch.object(r,"same_launcher",return_value=False), patch.object(r,"runs",return_value=[]), patch.object(r,"dispatch") as dispatch:
            r.launcher()
            dispatch.assert_called_once_with(r.LAUNCHER)

    def test_stable_recovery_and_no_rebuild(self):
        with patch.object(r,"runs",side_effect=[[run(conclusion="success")],[run(conclusion="success")],[]]), patch.object(r,"release",return_value={}), patch.object(r,"ancestor",return_value=True), patch.object(r,"local_commit",return_value=False), patch.object(r.subprocess,"check_output",return_value=SHA+"\n"), patch.object(r,"dispatch") as dispatch:
            r.stable()
            dispatch.assert_called_once_with(r.STABLE)

    def test_success_hidden_by_cancelled_pushes(self):
        cancelled = [run(number=i, conclusion="cancelled") for i in range(2, 102)]
        with patch.object(r,"runs",side_effect=[cancelled,[run(conclusion="success")],[]]), patch.object(r,"release",return_value={}), patch.object(r,"ancestor",return_value=True), patch.object(r,"local_commit",return_value=False), patch.object(r.subprocess,"check_output",return_value=SHA+"\n"), patch.object(r,"retry"), patch.object(r,"dispatch") as dispatch:
            r.stable()
            dispatch.assert_called_once_with(r.STABLE)

    def test_skipped_publication_does_not_block_recovery(self):
        candidate = run(conclusion="success")
        skipped = run(number=2, conclusion="skipped", event="workflow_run")
        with patch.object(r,"runs",side_effect=[[candidate],[candidate],[skipped]]), patch.object(r,"release",return_value={}), patch.object(r,"ancestor",return_value=True), patch.object(r,"local_commit",return_value=False), patch.object(r.subprocess,"check_output",return_value=SHA+"\n"), patch.object(r,"dispatch") as dispatch, patch.object(r,"retry") as retry:
            r.stable()
            dispatch.assert_called_once_with(r.STABLE)
            retry.assert_not_called()

    def test_launcher_only_commit_does_not_rebuild_game(self):
        def git_output(args, **kwargs):
            return "b"*40+"\n"+SHA+"\n" if "rev-list" in args else "b"*40+"\n"
        with patch.object(r,"runs",return_value=[run(conclusion="success")]), patch.object(r,"release",return_value=game_release()), patch.object(r,"ancestor",return_value=True), patch.object(r,"same_game",return_value=True), patch.object(r.subprocess,"check_output",side_effect=git_output), patch.object(r,"dispatch") as dispatch:
            r.stable()
            dispatch.assert_not_called()

    def test_stable_already_current(self):
        with patch.object(r,"runs",return_value=[run(conclusion="success")]), patch.object(r,"release",return_value=game_release()), patch.object(r,"ancestor",return_value=True), patch.object(r.subprocess,"check_output",return_value=SHA+"\n"), patch.object(r,"dispatch") as dispatch:
            r.stable()
            dispatch.assert_not_called()

if __name__ == "__main__":
    unittest.main()
