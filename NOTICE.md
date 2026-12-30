# Notices

Derby or Not Derby is an unofficial, free, non-commercial fan project. It contains no code, picture, sound, model or track from Destruction Derby. It is not made, approved or supported by Sony Interactive Entertainment, owner of the Destruction Derby and PlayStation trademarks, or by the developers of the game.

The files of this project are under the PolyForm Noncommercial License 1.0.0 ([LICENSE.md](LICENSE.md)), except the components below, which keep their own licences.

| Component | Use | Licence |
| --- | --- | --- |
| [psxrecomp](https://github.com/RetroPortingToolKit/psxrecomp), Copyright (c) 2026 Matthew Stanley | turns the player's disc into a PC program | PolyForm Noncommercial 1.0.0, with [additional permissions](https://github.com/RetroPortingToolKit/psxrecomp/blob/master/PERMISSIONS.md). Changed here by `tools/psxrecomp.patch` |
| Components inside psxrecomp (OpenBIOS, libchdr, TCC and others) | | see `psxrecomp/THIRD_PARTY_ATTRIBUTION.md` |
| [recomp-ui](https://github.com/RetroPortingToolKit/recomp-ui), Copyright (c) 2026 Matthew Stanley | launcher library | MIT |
| [Godot Engine](https://godotengine.org), Copyright (c) 2014-present Godot Engine contributors, Copyright (c) 2007-2014 Juan Linietsky, Ariel Manzur | Enhanced picture | MIT, full text in [licenses/Godot.txt](licenses/Godot.txt) |
| [Anton](https://github.com/googlefonts/AntonFont) typeface, by The Anton Project Authors | lettering of the logo, drawn as shapes | SIL Open Font License 1.1 |

## Announcer

The announcer's lines in `speaker.zip` were written for this project and generated with [ElevenLabs](https://elevenlabs.io) (elevenlabs.io), voice "David - Sports Arena Announcer", on the free plan: non-commercial use only, with attribution. No voice from the game is included.

The crowd was made from synthetic voices. The engine is synthesised by the program.

## Added in 0.2.0

- Anton, typeface by the Anton Project Authors, SIL Open Font License 1.1 (`licenses/Anton.txt`): the 180! lettering.
- Crowd sounds: made for this project by `tools/sound/ambiance.py`, from synthetic voices and computed noise.
- Loose body panels and tyres: Jolt Physics, part of Godot Engine.

## Added in 0.3.0

- Tyres (`godot/data/bruits/pneu-*`, `gomme-*`): `tools/sound/bruits.py`, from CC0 1.0 recordings of the npm package [game-sound-effects](https://www.npmjs.com/package/game-sound-effects) 0.2.6 (Freesound, FSD50K).
- Crashes, broken glass, falling parts and scraping (`godot/data/bruits/gros-*`, `choc-*`, `verre-*`, `piece-*`, `racle-*`): mixed by `tools/sound/accidents.py` from real recordings only:
  - crashes by squareal, magnuswaker, craigsmith, PauliusI, softwalls ("Car accident. Real. Interior."), CogFireStudios, moxobna, Logicogonist, mickyman5000, LPA134, harrisonlace, Pol, qubodup, and glass by unfa, chewiesmissus and Kneeling: [Freesound](https://freesound.org), CC0 1.0, as cut in [rust_car_engine](https://github.com/plasmix2/rust_car_engine) by plasmix2 (full list in its `assets/audio/CREDITS.md`);
  - bending metal, glass and debris from the sound pack of [rallybench](https://github.com/matthewthedude/rallybench) by @matthewabides, [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/), cut and mixed for this project; it is itself made from CC0 recordings of Freesound (full list in its `docs/sounds.md`).
- Air of each track, helicopter, generator, sirens, fire, explosions, fireworks, barrels, hay (`godot/data/bruits/lieu-*`, `helico-*`, `feu-*`...): made for this project by `tools/sound/lieux.py`, computed sound mixed with CC0 1.0 recordings of the same npm package.
- Derby car (`godot/data/auto.bin`, `godot/data/froisse.bin`): modelled for this project by `tools/art/derby_car.py` and `tools/art/derby_car_export.py` (Blender). Its colours and door paintings are read from the player's disc at run time.
- Trackside props, helicopter, airship (`godot/data/objets.bin`) and people (`godot/data/gens.bin`): modelled for this project by `tools/art/props.py` (Blender) and `tools/art/people.py`.
- Brick, plaster, steel and wood detail of the scenery, and the panorama reflected by the metal lettering: made from [Poly Haven](https://polyhaven.com) photographs, CC0 1.0. Rock, leaves, bark and smoke are computed by `tools/art`.
- Trees, menus and lettering: modelled for this project and rendered with [Blender](https://www.blender.org) by `tools/art/trees.py` and `tools/art/menu.py`. The menu lettering uses Archivo, by The Archivo Project Authors, SIL Open Font License 1.1.

## Added in 0.95.0

- Intro film (`godot/intro.ogv`, one minute): made for this project in [Blender](https://www.blender.org) and rendered on [SheepIt](https://www.sheepit-renderfarm.com). Drivers' and spectators' bodies: [MakeHuman](http://www.makehumancommunity.org), CC0 1.0. Cars, helmets, stadium, sky, fire and smoke: made for this project. Music: made for this project. Its sounds are real recordings, cut and mixed for the film; the full list, with the authors of the CC BY 4.0 recordings, is in [licenses/intro-credits.txt](licenses/intro-credits.txt).
