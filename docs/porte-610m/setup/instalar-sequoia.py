#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
# Copyright (C) 2026 Roger Luft <https://github.com/RLuf>
# Part of the Radeon 610M macOS port: https://github.com/RLuf/hackintosh-radeon-610m-sequoia
"""Drives fzmacinstall.sh to write the macOS Sequoia installer to an external disk, with no questions asked.

Each answer is tied to the TEXT of the question, not to the order. Unknown question: the script stops and nothing is
confirmed. The disk is only confirmed if the serial number read now is the expected one.

Usage (as root, on the machine's Linux):
  FZ_WORKDIR=/dir/with/free-space python3 instalar-sequoia.py /path/fzmacinstall.sh /dev/sdX SERIAL [log]

On Deepin 25 the system sgdisk (1.0.9 with libpopt 1.19) fails. Use the sgdisk-atalho.sh shortcut:
  sudo env PATH=/mnt/dados/fzwork/bin:/usr/sbin:/usr/bin:/sbin:/bin FZ_WORKDIR=... TMPDIR=... python3 instalar-sequoia.py ...
"""
import os, pty, re, select, subprocess, sys, time

script, disk, serial = sys.argv[1], sys.argv[2], sys.argv[3]
logpath = sys.argv[4] if len(sys.argv) > 4 else "/tmp/instalar-sequoia.log"
TIMEOUT_TOTAL, QUIET = 3600, 1.0

def disk_serial():
    return subprocess.run(["lsblk", "-dno", "SERIAL", disk], capture_output=True, text=True).stdout.strip()

if os.geteuid() != 0:
    sys.exit("run as root")
if disk_serial() != serial:
    sys.exit("disk %s does not have serial %s; nothing was done" % (disk, serial))

def pick_disk(buf):
    for line in buf.splitlines():
        m = re.match(r"\s+(\d+)\s+(\S+)\s", line)
        if m and m.group(2) == disk and "livre" in line:
            return m.group(1)
    return None

def pick_version(buf):
    m = re.findall(r"^\s+(\d+)\)\s+.*Sequoia", buf, re.M)
    return m[-1] if m else None

def confirm(buf):
    if "(%s)" % disk in buf and disk_serial() == serial:
        return disk
    return None

# (fragment of the question, answer or function). The first one that matches the last line wins.
RULES = [
    ("Digite o caminho exato", confirm),
    ("Disco de destino", pick_disk),
    ("Perfil", "1"),
    ("Rede", "1"),
    ("Esconder o NVMe/SSD interno", "s"),
    ("Teclado ABNT2", "s"),
    ("driver do trackpad I2C", "s"),
    ("OpenCore DEBUG", "s"),
    ("Versão", pick_version),
    ("revisão do plano ao Claude", "n"),
    ("Preparar esses ajustes", "s"),
    ("Fuso horário", ""),
    ("Nome da máquina", ""),
    ("chave PÚBLICA de SSH", ""),
    ("com.apple.recovery.boot já baixada", ""),
    ("Board-ID do recovery", ""),
    ("Partição EFI, OpenCore", ""),
    ("Partição CATREC, recovery", ""),
    ("Partição MACOS", ""),
    ("Menu", "1"),
    ("entrada fixa no firmware", "n"),
    ("Testar o boot deste destino", "n"),
    ("Opção", "1"),
]

pid, fd = pty.fork()
if pid == 0:
    os.chdir(os.path.dirname(os.path.abspath(script)))
    os.execvp("bash", ["bash", script])

log = open(logpath, "w", buffering=1)
strip = re.compile(r"\x1b\[[0-9;]*[A-Za-z]")
buf, since, start, last, status = "", "", time.time(), time.time(), None
answered = 0
while True:
    if time.time() - start > TIMEOUT_TOTAL:
        log.write("\n[script] timed out\n"); os.kill(pid, 15); status = 3; break
    r, _, _ = select.select([fd], [], [], 0.3)
    if r:
        try:
            data = os.read(fd, 65536)
        except OSError:
            data = b""
        if not data:
            break
        text = strip.sub("", data.decode("utf-8", "replace")).replace("\r", "")
        log.write(text); buf += text; since += text; last = time.time()
        continue
    tail = since.rstrip(" ")
    if since.endswith(": ") and time.time() - last >= QUIET:
        question = tail.splitlines()[-1] if tail.splitlines() else ""
        for key, ans in RULES:
            if key in question:
                value = ans(since) if callable(ans) else ans
                if value is None:
                    log.write("\n[script] could not safely answer: %s\n" % question)
                    os.kill(pid, 15); status = 2
                else:
                    log.write("\n[script] answer to '%s': '%s'\n" % (key, value))
                    os.write(fd, (value + "\n").encode()); since = ""; answered += 1; last = time.time()
                break
        else:
            log.write("\n[script] unknown question, stopped: %s\n" % question)
            os.kill(pid, 15); status = 2
        if status:
            break
try:
    _, st = os.waitpid(pid, 0)
    rc = os.waitstatus_to_exitcode(st)
except ChildProcessError:
    rc = -1
log.write("\n[script] end: answers=%d code=%s stop=%s\n" % (answered, rc, status))
sys.exit(status or (0 if rc == 0 else 1))
