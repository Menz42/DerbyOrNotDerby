<p align="center"><img src="media/grid.png" alt="Derby or Not Derby" width="920"></p>

# Derby or Not Derby

*[Version française](README.fr.md)*

To crash, or not to crash? An unofficial fan project that lets you play **your own copy** of Destruction Derby (PlayStation, 1995, European version) on PC, in two versions you can switch between at any time:

- **Enhanced**: tracks, cars, light, shadows, smoke, crowd and damage drawn again in high definition at up to 60 fps, V8 engine sound and a US arena announcer.
- **Original**: the 1995 picture and sound, in 4:3.

> **The game is not included.** You need an image of your own disc, European version **SCES-00008**. Nothing from the game is in this repository or in its downloads: no code, no pictures, no sound, no track. Everything is built on your computer from your disc.

## What you need

- Windows 10 or 11, 64-bit, or Linux, with a graphics card that supports Vulkan
- Your disc image as a `.cue` file with its `.bin` files, all in the same folder
- [Python 3.11 or newer](https://www.python.org/downloads/) (on Windows, tick "Add python.exe to PATH")
- An Internet connection for the first start, and about 5 GB of free space

## Start

1. Download the archive from the **Releases** page and extract it to a folder of your own (not Program Files).
2. Start `DerbyOrNotDerby.exe` (`DerbyOrNotDerby` on Linux). A one-minute intro film plays first: any key, button or click skips it.
3. In the menu, choose **Disc image** and select your `.cue` file.
4. Choose **PLAY**.

The first time only, the game is built from your disc: allow 10 to 30 minutes. Each track is then prepared on its first visit, in a few seconds.

The archive is not signed, so Windows may show a warning when you start it.

## Menu

| Setting | Choices |
| --- | --- |
| Disc image | your `.cue` file, checked before each game |
| Version | Enhanced or Original |
| Resolution | Auto (60 fps), 720p, 900p, 1080p, 1440p, 4K, depending on your screen |
| Effects | Auto, Fast, Good, Very good, Maximum |
| Display | full screen or window |
| Announcer | US arena or original voices |
| Language | French or English |

The menus inside the game stay in the language of your disc.

## Controls

| Action | Keyboard | Gamepad |
| --- | --- | --- |
| Accelerate, brake | Up, Down | Cross / A or right trigger, Square / X or left trigger |
| Steer | Left, Right | D-pad or left stick |
| Confirm | Enter | Cross / A |
| Pause | P | Start |
| **Original / Enhanced** | **O** | **press the left stick** |
| Announcer: US arena or original | J | |
| Original textures only | T | |
| Original car models | V | |
| Effects 1 to 4, 0 for Auto | 1 2 3 4 0 | |
| 4:3 or full width in menus | F10 | |
| Full screen | F11 | |
| Quit | Esc | |

## If something goes wrong

- **The build failed**: open `build-log.txt` next to the game. The last lines say why.
- **"This is not the expected European Destruction Derby disc"**: only SCES-00008 works. Track 1 must be 17,505,936 bytes, MD5 `404b066fdb3ca0e6df736693e3a302c7`.
- **It is not smooth**: set Resolution and Effects to Auto, or choose 720p.

## Build from source

```
git clone <this repository>
tools/build_game.sh "/path/to/Destruction Derby (Europe).cue"      # tools\build_game.cmd on Windows
```

This builds the game part. For the Enhanced part, open `godot/` in [Godot 4.7](https://godotengine.org) and export it next to this file. `tools/make_release.py` puts together the archive for players.

The intro film (`godot/intro.ogv`) is too large for the repository; without it, the game opens directly on its menu.

How it works: [psxrecomp](https://github.com/RetroPortingToolKit/psxrecomp) turns the program on your disc into a native program. It runs out of sight and tells the Godot part where everything is, 25 times per second; Godot draws the picture.

## Launchers

`recomplauncher.json` describes the game for [RecompLauncher](https://recomplauncher.com) and other launchers. To start a race without the menu: `DerbyOrNotDerby -- "disque=/path/game.cue"`, with any of `mode=original`, `lignes=1080`, `qualite=3`, `ecran=fenetre`, `speaker=origine`, `langue=en`.

Memory cards are in the `saves` folder next to the game. Settings and prepared tracks are in the usual folder of Godot games (`%APPDATA%\Godot\app_userdata\Derby or Not Derby` on Windows). When `RECOMPLAUNCHER_DATA` is set, all three go there.

## Licence

Free, for **non-commercial** use only: see [LICENSE.md](LICENSE.md) and [NOTICE.md](NOTICE.md). Destruction Derby is a trademark of Sony Interactive Entertainment. It is named here only to say which disc you need. This project is not made, approved or supported by Sony or by the developers of the game.
