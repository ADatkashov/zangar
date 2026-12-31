"""Host-by-host rollout, recording of the released image and the GitHub mirror (no network, no cloud)."""
import json
import os
import subprocess
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DEPLOY = ROOT / "infrastructure/deploy"
OLD, NEW = ("registry.test/beauty@sha256:" + c * 64 for c in "ab")


class Sandbox(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        (self.root / "bin").mkdir()
        self.env = {**os.environ, "PATH": f"{self.root / 'bin'}:{os.environ['PATH']}", "STUB": str(self.root)}

    def stub(self, name, body):
        path = self.root / "bin" / name
        path.write_text("#!/usr/bin/env bash\n" + body)
        path.chmod(0o755)

    def run_script(self, script, *args, **env):
        return subprocess.run(["bash", str(script), *args], env={**self.env, **env}, capture_output=True, text=True)


class RolloutTest(Sandbox):
    def setUp(self):
        super().setUp()
        # One state file per host; host "bad" rejects the new image, host "gone" cannot be reached.
        self.stub("ssh", f'''
args=("$@")
for i in "${{!args[@]}}"; do [[ ${{args[i]}} == deploy@* ]] && break; done
host=${{args[i]#*@}}; command=${{args[i+3]}}; image=${{args[i+5]:-}}; previous=${{args[i+6]:-}}
[[ $host == gone ]] && exit 255
case $command in
  status) echo "current=$(cat "$STUB/$host" 2>/dev/null)"; echo "previous=$(cat "$STUB/$host.previous" 2>/dev/null)";;
  restore) echo "$image" > "$STUB/$host"; echo "$previous" > "$STUB/$host.previous";;
  release) [[ $host == bad ]] && exit 1
    cp "$STUB/$host" "$STUB/$host.previous"; echo "$image" > "$STUB/$host"
    [[ $host == dropped ]] && exit 255; exit 0;;
esac
''')

    def rollout(self, *hosts):
        for host in hosts:
            (self.root / host).write_text(OLD + "\n")
        return self.run_script(DEPLOY / "rollout.sh", "beauty", NEW, *hosts, ZANGAR_SETTLE_SECONDS="0")

    def running(self, host):
        return (self.root / host).read_text().strip()

    def test_every_host_gets_the_new_image(self):
        result = self.rollout("a1", "a2")
        self.assertEqual(0, result.returncode, result.stderr)
        self.assertEqual([NEW, NEW], [self.running("a1"), self.running("a2")])

    def test_a_failing_host_restores_the_updated_ones_and_leaves_the_rest(self):
        result = self.rollout("a1", "bad", "a3")
        self.assertNotEqual(0, result.returncode)
        self.assertEqual([OLD, OLD, OLD], [self.running(h) for h in ("a1", "bad", "a3")])

    def test_a_dropped_connection_after_the_release_is_noticed_and_undone(self):
        (self.root / "a1.previous").write_text("older\n")
        result = self.rollout("a1", "dropped")
        self.assertNotEqual(0, result.returncode)
        self.assertEqual([OLD, OLD], [self.running("a1"), self.running("dropped")])
        self.assertNotEqual(NEW, (self.root / "a1.previous").read_text().strip(), "the rejected image is not kept")

    def test_an_unreachable_host_changes_nothing(self):
        result = self.rollout("a1", "gone")
        self.assertIn("nothing changed", result.stderr)
        self.assertEqual(OLD, self.running("a1"))

    def test_mutable_tags_and_odd_host_names_are_refused(self):
        for args in (("beauty", "registry.test/beauty:latest", "a1"), ("beauty", NEW, "-oProxyCommand=x")):
            self.assertNotEqual(0, self.run_script(DEPLOY / "rollout.sh", *args).returncode, args)


class RecordImageTest(Sandbox):
    def record(self, keys_after, service="beauty", note="release beauty sha256:" + "b" * 64):
        version = lambda i, keys, text: json.dumps(
            {"name": "zangar-prod-beauty", "currentVersion": {"id": i, "payloadEntryKeys": keys, "description": text}})
        (self.root / "before").write_text(version("v1", ["DB_PASSWORD"], ""))
        (self.root / "after").write_text(version("v2", keys_after, note))
        self.stub("curl", '''
cat >/dev/null
echo "$@" >> "$STUB/curl.log"
if [[ "$*" == *:addVersion ]]; then touch "$STUB/added"; echo '{}'
elif [[ -f $STUB/added ]]; then cat "$STUB/after"; else cat "$STUB/before"; fi
''')
        return self.run_script(DEPLOY / "record-image.sh", "record", "e6qsecret", service, NEW, YC_IAM_TOKEN="t0ken",
                               ZANGAR_POLL_ATTEMPTS="1", ZANGAR_POLL_INTERVAL="0")

    def test_new_version_is_based_on_the_current_one(self):
        result = self.record(["DB_PASSWORD", "ZANGAR_IMAGE"])
        self.assertEqual(0, result.returncode, result.stderr)
        log = (self.root / "curl.log").read_text()
        self.assertIn('"baseVersionId":"v1"', log)
        self.assertNotIn("t0ken", log, "the token must not be on the command line")

    def test_lost_entries_and_somebody_elses_version_are_errors(self):
        self.assertIn("DB_PASSWORD", self.record(["ZANGAR_IMAGE"]).stderr)
        (self.root / "added").unlink()
        self.assertNotEqual(0, self.record(["DB_PASSWORD"], note="edited by hand").returncode)

    def test_another_services_secret_is_refused(self):
        result = self.record(["DB_PASSWORD"], service="home-services")
        self.assertIn("does not belong", result.stderr)
        self.assertFalse((self.root / "added").exists())


class MirrorImageTest(Sandbox):
    def test_unsigned_images_are_not_copied(self):
        self.stub("cosign", "exit 1\n")
        self.stub("docker", 'touch "$STUB/copied"\n')
        result = self.run_script(DEPLOY / "mirror-image.sh", NEW, "registry.test/x/beauty", COSIGN_IDENTITY_REGEXP="^x$")
        self.assertNotEqual(0, result.returncode)
        self.assertFalse((self.root / "copied").exists())


class GitMirrorTest(Sandbox):
    def git(self, *args, cwd):
        subprocess.run(["git", "-c", "user.name=t", "-c", "user.email=t@example.test", *args], cwd=cwd,
                       check=True, capture_output=True)

    def refs(self, repository):
        out = subprocess.run(["git", "for-each-ref", "--format=%(refname)"], cwd=repository, capture_output=True,
                             text=True, check=True)
        return set(out.stdout.split())

    def test_branches_and_tags_follow_and_an_empty_source_wipes_nothing(self):
        source, target, empty = (self.root / n for n in ("source", "target.git", "empty.git"))
        self.git("init", "-q", "-b", "main", str(source), cwd=self.root)
        self.git("commit", "-q", "--allow-empty", "-m", "one", cwd=source)
        self.git("branch", "feature", cwd=source)
        self.git("tag", "v1", cwd=source)
        self.git("update-ref", "refs/pull/1/head", "HEAD", cwd=source)
        for bare in (target, empty):
            self.git("init", "-q", "--bare", str(bare), cwd=self.root)
        script = ROOT / "infrastructure/gitlab/server/mirror.sh"
        env = {"TARGET_URL": str(target), "MIRROR_DIR": str(self.root / "work.git")}
        self.assertEqual(0, self.run_script(script, SOURCE_URL=str(source), **env).returncode)
        self.assertEqual({"refs/heads/main", "refs/heads/feature", "refs/tags/v1"}, self.refs(target))
        self.git("branch", "-D", "feature", cwd=source)
        self.assertEqual(0, self.run_script(script, SOURCE_URL=str(source), **env).returncode)
        self.assertEqual({"refs/heads/main", "refs/tags/v1"}, self.refs(target))
        unrelated = self.root / "unrelated"
        self.git("init", "-q", "-b", "main", str(unrelated), cwd=self.root)
        self.git("commit", "-q", "--allow-empty", "-m", "other", cwd=unrelated)
        self.assertNotEqual(0, self.run_script(script, SOURCE_URL=str(unrelated), **env).returncode)
        self.assertEqual({"refs/heads/main", "refs/tags/v1"}, self.refs(target))
        self.assertNotEqual(0, self.run_script(script, SOURCE_URL=str(empty), **env).returncode)
        self.assertEqual({"refs/heads/main", "refs/tags/v1"}, self.refs(target))


if __name__ == "__main__":
    unittest.main()
