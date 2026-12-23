"""Run with python3 -m unittest discover -s services/docker/tests."""
import os
from pathlib import Path
import subprocess
import tempfile
import unittest

ENTRYPOINT = Path(__file__).resolve().parents[3] / "scripts" / "docker-init.sh"

# Every command of the entrypoint that would touch the machine is replaced: the logs stay
# in $CALLS. The rotation loop ends at its first one-minute sleep.
STUBS = r"""
mkdir() { :; }
chmod() { :; }
cp() { echo "cp $*" >>"$CALLS"; }
source() { :; }
uv() { :; }
hiddify() { :; }
tail() { wait; }
function /opt/hiddify-manager/scripts/install.sh { :; }
function /opt/hiddify-manager/scripts/status.sh { :; }
sleep() { if [ "$1" = 60 ]; then echo "sleep $1" >>"$CALLS"; exit 0; fi; }
logrotate() { echo "logrotate $*" >>"$CALLS"; return "$LOGROTATE_STATUS"; }
"""


class LogRotationTests(unittest.TestCase):
    def run_entrypoint(self, logrotate_status):
        with tempfile.TemporaryDirectory() as tmp:
            stubs, calls = Path(tmp, "stubs.sh"), Path(tmp, "calls")
            stubs.write_text(STUBS)
            calls.touch()
            env = dict(os.environ, BASH_ENV=str(stubs), CALLS=str(calls),
                       LOGROTATE_STATUS=str(logrotate_status),
                       REDIS_URI_MAIN="redis://example", SQLALCHEMY_DATABASE_URI="mysql://example")
            result = subprocess.run(["bash", str(ENTRYPOINT)], cwd=tmp, env=env, timeout=30,
                                    capture_output=True, text=True)
            self.assertEqual(result.returncode, 0, result.stderr)
            return calls.read_text().splitlines(), result.stdout

    def test_entrypoint_rotates_the_file_logs_every_minute(self):
        calls, _ = self.run_entrypoint(0)
        self.assertIn("cp /opt/hiddify-manager/scripts/common/logrotate.conf /etc/logrotate.d/hiddify", calls)
        self.assertIn("logrotate /etc/logrotate.d/hiddify", calls)
        self.assertIn("sleep 60", calls)

    def test_failed_rotation_is_reported_and_retried(self):
        calls, output = self.run_entrypoint(1)
        self.assertIn("sleep 60", calls)
        self.assertIn("log rotation failed", output)


if __name__ == "__main__":
    unittest.main()
