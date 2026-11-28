"""Run the LAN integration test on two independent loopback ENet peers."""
from pathlib import Path
import subprocess
import tempfile
import time

root = Path(__file__).resolve().parents[1]
cmd = ["godot", "--headless", "--path", str(root), "-s", "res://tests/lan_peer.gd", "--"]
with tempfile.TemporaryDirectory() as directory:
    log = Path(directory) / "host.log"
    with log.open("w") as output:
        host = subprocess.Popen(cmd + ["--server-test"], stdout=output, stderr=subprocess.STDOUT)
        try:
            deadline = time.monotonic() + 10
            while "TEST_HOST_LISTENING" not in log.read_text():
                if host.poll() is not None or time.monotonic() >= deadline:
                    raise RuntimeError(log.read_text())
                time.sleep(0.05)
            client = subprocess.run(cmd + ["--client-test"], capture_output=True, text=True, timeout=22)
            print(client.stdout, client.stderr)
            client.check_returncode()
            assert "TEST_CLIENT_MOVEMENT_FRAG_SYNC" in client.stdout
            assert host.wait(timeout=8) == 0 and "TEST_HOST_FRAG" in log.read_text()
        finally:
            if host.poll() is None:
                host.terminate()
            host.wait()
            print(log.read_text())
