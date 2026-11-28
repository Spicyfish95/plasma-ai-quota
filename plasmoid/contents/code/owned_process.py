import os
from pathlib import Path
import signal
import sys


def command(*arguments):
    return [sys.executable, "-B", str(Path(__file__).resolve()), str(os.getpid()), *arguments]


if __name__ == "__main__":
    import ctypes

    # Keep the subprocess bound to the quota worker when Plasma kills the worker.
    parent, program, *arguments = sys.argv[1:]
    pr_set_pdeathsig = 1
    libc = ctypes.CDLL(None)
    if libc.prctl(pr_set_pdeathsig, signal.SIGKILL, 0, 0, 0) != 0 or os.getppid() != int(parent):
        sys.exit(1)
    os.execvp(program, [program, *arguments])
