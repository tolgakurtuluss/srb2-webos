# Sonic Robo Blast 2 for LG webOS TVs

[Sonic Robo Blast 2](https://www.srb2.org) (SRB2), the free 3D Sonic fan game by Sonic Team Junior, running natively on LG webOS TVs. The package holds SRB2 2.2.15 built for the TV's 32-bit ARM chip, plus the unchanged official game data, so nothing else is needed.

![SRB2's tutorial zone on an LG TV](docs/screenshots/tutorial-zone-tv.jpg)

*The tutorial zone on an LG webOS 5 TV, played with a gamepad (0.1.2, Fullscreen off).*

> Status: 0.1.2. Runs on a webOS 5 TV and plays with a gamepad. The TV remote doesn't reach the game yet; 0.1.1 and later log its keys to find out why. Other webOS versions pass the load check (1.2 to 11) but haven't been played on yet, so reports are welcome.

## Features

- The full SRB2 2.2.15 game: story, Record Attack, NiGHTS, multiplayer, with its own data unchanged
- Online play on the regular SRB2 server list (same version as the PC game), and LAN games
- Gamepads: any pad SDL knows gets the same layout as an Xbox pad; LG's virtual gamepads are skipped when a real pad is plugged in
- TV remote: menus, and simple play with the arrows and colour keys
- Software renderer at 960x540 by default, capped at 35 frames a second, to suit TV processors
- Ships webosbrew's SDL-webOS 2.30, with a way back to the TV's own SDL

## Install

The `.ipk` is about 165 MB, so check that the TV has room first.

- **webOS Dev Manager** or **Homebrew Channel** (rooted TVs): install `com.tk.srb2_<version>_arm.ipk`.
- **Developer Mode + ares CLI**: `ares-install --device <your tv> com.tk.srb2_<version>_arm.ipk`

Then start **Sonic Robo Blast 2** from the TV's app list.

## Controls

| | Gamepad | TV remote (in a level) |
|---|---|---|
| Move | left stick | arrows |
| Camera | right stick | – |
| Jump | A | OK or Green |
| Spin | X | Red |
| Fire / fire normal | right trigger / left trigger | – |
| Camera toggle / reset | LB / – | Yellow / Blue |
| Center view | RB | – |
| Weapons | d-pad left / right | – |
| Toss flag / scores | d-pad up / down | – |
| Menu | Start | Back |
| Pause | – | Pause or Play |

In menus the d-pad or left stick moves, **A** picks and **B** goes back; on the remote the arrows move, OK or Green picks, Back or Red goes back. Controls can be changed in **Options > Control Setup**. A USB keyboard works too.

## Settings, saves and logs

Settings, saves, addons, screenshots and logs are kept in the app's home folder on the TV, in `.srb2/`:

- `stdout.log`: start-up messages from the TV side (which SDL loaded, display size, gamepads)
- `logs/`: SRB2's own log of each start
- `crash-log.txt`: written if the game crashes, with a backtrace

TV defaults differ from the PC game: 960x540 instead of 1280x800, fullscreen off (the window already fills the TV; SDL's fullscreen mode squeezed the picture), a 35 FPS cap, the mouse off (the Magic Remote pointer would turn the camera) and normal fire on the left trigger. **Options > Video Options** has 854x480 if the game is slow, and 1280x720 or 1920x1080 if your TV keeps up. Below 400 pixels of height, menus and text are drawn at 1x and get hard to read.

### If the game doesn't start

The game first uses the SDL it ships (SDL-webOS). If that can't open the display, it starts again on the TV's own SDL (webOS 5 and newer) and remembers that in `.srb2/use-tv-sdl`. Delete that file to try the bundled SDL again.

## Not supported yet

- The OpenGL renderer: SRB2's needs desktop OpenGL, and TVs only have OpenGL ES.
- MIDI music and tracker music from addons (the base game's music is OGG and plays).

## Build

```
scripts/build.sh
```

Needs Linux with git, curl, cmake, make, python3 with pip, unzip, node and npm. It downloads the [openlgtv webOS SDK](https://github.com/openlgtv/buildroot-nc4), SRB2 at the 2.2.15 tag, the official `SRB2-v2215-Full.zip` (checked by SHA-256) and the libraries below at pinned versions, applies `patches/srb2-webos.patch`, builds and packs the `.ipk` into `dist/` with LG's `ares-package`.

Built into the game: SDL Mixer X (OGG, FLAC, MP3, WAV), libpng, curl and OpenSSL. Shipped next to it: SDL-webOS (`lib/`) and Mozilla's CA list (`cacert.pem`).

`compat/check-compat.py` checks the build against library lists from 14 real firmwares (webOS 1.2 to 11), both with the bundled SDL and on the TV's own SDL. CI runs the build and this check on every push and publishes a release when the version in `webos/appinfo.json` changes.

For a walkthrough of the changes, see [PORTING.md](PORTING.md).

## License

SRB2 and this port are GPL-2.0-or-later. See [THIRD_PARTY.md](THIRD_PARTY.md) for every part in the package and its license; the texts are inside the app in `licenses/`.

Sonic Robo Blast 2 is a fan game by Sonic Team Junior, who are not affiliated with SEGA or Sonic Team. This port is not made or endorsed by Sonic Team Junior, SEGA or LG.
