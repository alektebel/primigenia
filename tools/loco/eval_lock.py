"""One movement-eval run at a time on this machine. The lock is build/movement-eval.lock = {"pid", "label", "started"}.
A lock whose pid is alive refuses the new run (exit message names the pid; nothing is killed). A lock whose pid is gone is STALE: it is
reported, taken over, and the run goes on (a stale lock never kills anything)."""
import json
import os
import sys
import time

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
LOCK = os.path.join(ROOT, "build", "movement-eval.lock")


def _alive(pid):
    try:
        os.kill(pid, 0)
        return True
    except ProcessLookupError:
        return False
    except PermissionError:
        return True


def acquire(label):
    os.makedirs(os.path.dirname(LOCK), exist_ok=True)
    if os.path.exists(LOCK):
        try:
            info = json.load(open(LOCK))
        except Exception:
            info = {"pid": -1}
        pid = int(info.get("pid", -1))
        if pid > 0 and _alive(pid):
            print("LOCKED: movement-eval run '%s' is already running (pid %d, started %s). Not starting a second one; nothing was killed." % (
                info.get("label"), pid, info.get("started")), file=sys.stderr)
            sys.exit(1)
        print("note: stale lock from pid %s ('%s', %s): that process is gone; taking the lock over (reported, nothing killed)." % (
            pid, info.get("label"), info.get("started")), file=sys.stderr)
    with open(LOCK, "w") as f:
        json.dump({"pid": os.getpid(), "label": label, "started": time.strftime("%Y-%m-%d %H:%M:%S")}, f)


def release():
    try:
        info = json.load(open(LOCK))
        if int(info.get("pid", -1)) == os.getpid():
            os.remove(LOCK)
    except Exception:
        pass
