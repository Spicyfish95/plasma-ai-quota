import os
from pathlib import Path
import select
import subprocess
import time


def desktop_processes(executable):
    for process in Path("/proc").iterdir():
        if not process.name.isdecimal():
            continue
        try:
            if (process / "comm").read_text().strip() != executable.name:
                continue
            fd = os.pidfd_open(int(process.name))
        except OSError:
            continue
        try:
            arguments = (process / "cmdline").read_bytes().split(b"\0")
            # The packaged app can rewrite child command lines into a single title.
            if (process.stat().st_uid == os.getuid()
                    and os.readlink(process / "exe").removesuffix(" (deleted)") == str(executable)
                    and os.path.basename(arguments[0]) == os.fsencode(executable.name)
                    and not any(arg.startswith(b"--type=") for arg in arguments[1:])):
                yield fd
                continue
        except OSError:
            pass
        os.close(fd)


def launch(executable, command, timeout=20):
    deadline = time.monotonic() + timeout
    for fd in desktop_processes(executable):
        try:
            waiter = select.poll()
            waiter.register(fd, select.POLLIN)
            if not waiter.poll(max(0, int((deadline - time.monotonic()) * 1000))):
                return 75
        finally:
            os.close(fd)
    return subprocess.call(command)


if __name__ == "__main__":
    raise SystemExit(launch(Path("/usr/lib/chatgpt/ChatGPT"),
                            ["/usr/bin/kstart", "--application", "chatgpt"]))
