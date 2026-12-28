#!/usr/bin/env python3
"""Puts together the archives for players: the Godot part exported for Windows
and Linux, plus everything needed to build the game from the player's disc.

  make_release.py --godot /path/to/Godot_v4.7 [--disc "game.cue"]

Only files known to git go in. The result is checked by check_no_game_data.py."""
import argparse, os, pathlib, shutil, subprocess, sys, zipfile
R = pathlib.Path(__file__).resolve().parent.parent
p = argparse.ArgumentParser(); p.add_argument("--godot", required=True); p.add_argument("--disc"); o = p.parse_args()
godot = str(pathlib.Path(o.godot).resolve())
if "g_spu_host_mute" not in (R / "psxrecomp/runtime/include/spu.h").read_text():
    subprocess.run(["git", "-C", R / "psxrecomp", "apply", R / "tools/psxrecomp.patch"], check=True)
def listed(d):      # files known to git, submodules included
    for l in subprocess.run(["git", "-C", R / d, "ls-files", "-s", "-z"], check=True, capture_output=True, text=True).stdout.split("\0"):
        if not l: continue
        f = (d + "/" if d else "") + l.split("\t", 1)[1]
        if not l.startswith("160000"): yield f
        elif (R / f / ".git").exists(): yield from listed(f)
SKIP = ("psxrecomp/docs/", "psxrecomp/.github/", "recomp-ui/.github/", "godot/", "media/", "tools/art/", "tools/make_release.py", "tools/check_no_game_data.py", ".git")
files = [f for f in [f for d in ("", "psxrecomp", "recomp-ui") for f in listed(d)] if not f.startswith(SKIP) and (R / f).is_file()]
version = (R / "VERSION").read_text().strip(); D = R / "dist"; shutil.rmtree(D, ignore_errors=True); bad = 0
subprocess.run([godot, "--headless", "--path", R / "godot", "--import"], check=True, capture_output=True)
for system, exe in (("Windows", "DerbyOrNotDerby.exe"), ("Linux", "DerbyOrNotDerby")):
    out = D / system; out.mkdir(parents=True)
    subprocess.run([godot, "--headless", "--path", R / "godot", "--export-release", system, out / exe], check=True, capture_output=True)
    name = "DerbyOrNotDerby-v%s-%s-x64" % (version, system); target = D / (name + ".zip")
    with zipfile.ZipFile(target, "w", zipfile.ZIP_DEFLATED, compresslevel=9) as z:
        for f in sorted(out.iterdir()): z.write(f, name + "/" + f.name)
        for f in files: z.write(R / f, name + "/" + f)
    print("%s  %.1f MB  %d files" % (target.name, target.stat().st_size / 1e6, len(files)))
    bad |= subprocess.run([sys.executable, R / "tools/check_no_game_data.py", target] + (["--disc", o.disc] if o.disc else [])).returncode
sys.exit(bad)
