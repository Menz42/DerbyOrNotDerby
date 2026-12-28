#!/usr/bin/env python3
"""Checks that a folder or a .zip holds nothing from the game.

  check_no_game_data.py <folder or zip> [--disc "Destruction Derby (Europe).cue"]

Always: no disc image, memory card, extracted program or generated code.
With --disc: also looks for any piece of the disc (64 bytes) in every file,
including inside .zip and .pck content that is not compressed."""
import argparse, io, pathlib, re, sys, zipfile
import numpy as np
BAD = re.compile(r"(\.(cue|iso|img|chd|mcd|srm|ccd|sub)|(^|/)(SCES|SLES|SLUS)_\d+[^/]*|(^|/)(generated|saves|disc|build-release)/[^/]*[^/]|Track \d+\)\.bin|DerbyOrNotDerby_Game[^/]*)$", re.I)
KNOWN = re.compile(r"^(psxrecomp|recomp-ui)/")      # upstream sources: checked by content, not by name

def files(p):
    if p.is_file(): src = [(n, z.read(n)) for z in [zipfile.ZipFile(p)] for n in z.namelist() if not n.endswith("/")]
    else: src = ((str(f.relative_to(p)).replace("\\", "/"), f.read_bytes()) for f in sorted(p.rglob("*")) if f.is_file() and ".git" not in f.relative_to(p).parts)
    for n, d in src:
        yield n, d
        if n.endswith(".zip"):
            z = zipfile.ZipFile(io.BytesIO(d))
            for m in z.namelist(): yield n + "/" + m, z.read(m)

def pieces(cue):
    """All 32-byte pieces of the disc's files, at offsets multiple of 32, that are not plain filling."""
    t = pathlib.Path(cue); out = []
    for n, b in enumerate(re.findall(r'FILE "([^"]+)"', t.read_text(errors="replace"))):
        a = np.fromfile(t.parent / b, np.uint8)
        a = a[: len(a) // 2352 * 2352].reshape(-1, 2352)
        out.append((a[:, 24:2072] if n == 0 else a[:, :2336]).reshape(-1, 32))
    a = np.concatenate(out); s = np.sort(a, 1); return a[(np.diff(s, axis=1) != 0).sum(1) >= 12]

def main():
    p = argparse.ArgumentParser(); p.add_argument("target"); p.add_argument("--disc"); o = p.parse_args(); wrong = []; count = size = 0
    if o.disc:
        disc = np.ascontiguousarray(pieces(o.disc)); key = np.sort(disc[:, :8].copy().view(np.uint64).ravel()); full = {x.tobytes() for x in disc}
    for n, d in files(pathlib.Path(o.target)):
        count += 1; size += len(d); m = n.split("/", 1)[1] if re.match(r"DerbyOrNotDerby[^/]*/", n) else n
        if BAD.search(m) and not KNOWN.match(m): wrong.append("forbidden file: " + n); continue
        if not o.disc: continue
        for k in range(8):
            q = np.frombuffer(d, np.uint64, max(0, (len(d) - k) // 8), k) if len(d) >= k + 8 else np.zeros(0, np.uint64)
            i = np.searchsorted(key, q); i[i == len(key)] = 0
            hit = next((int(j) * 8 + k for j in np.nonzero(key[i] == q)[0] if d[int(j) * 8 + k:int(j) * 8 + k + 32] in full and d[int(j) * 8 + k + 32:int(j) * 8 + k + 64] in full), None)
            if hit is not None: wrong.append("piece of the disc in %s at byte %d" % (n, hit)); break
    print("%d files, %.1f MB checked%s" % (count, size / 1e6, " against the disc" if o.disc else ""))
    for w in wrong: print("  " + w)
    print("NOTHING FROM THE GAME FOUND" if not wrong else "%d PROBLEM(S)" % len(wrong)); sys.exit(bool(wrong))
main()
