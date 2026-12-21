# Changelog

## 0.1.0

First release: Sonic Robo Blast 2 2.2.15 for LG webOS TVs.

- The full game with its data (single player, Record Attack, NiGHTS, multiplayer), unchanged, so it plays online with PC players on the same version.
- Software renderer at 640x360 by default, capped at 35 frames a second, to suit TV processors. Higher sizes (960x540, 1280x720, 1920x1080) are in **Options > Video Options**.
- Gamepads go through SDL's gamepad layer, so A, B, X, Y, the shoulders, triggers and sticks match SRB2's defaults on any pad. LG's virtual gamepads are skipped when a real one is plugged in.
- The TV remote works in menus, and plays the game: arrows move, OK or Green jumps, Red spins, Yellow switches the camera, Blue resets it, Back opens the menu.
- Music (OGG) and sound effects; MIDI music from addons is not supported yet.
- Master server list and addon downloads over https, with Mozilla's CA list in the app.
- Ships webosbrew's SDL-webOS 2.30; if it can't open the display, the game restarts on the TV's own SDL (webOS 5 and newer).
- Settings, saves, addons, screenshots and logs in `.srb2/` in the app's home folder.
- Fix for a SIGBUS crash on 32-bit ARM when a level's textures load (unaligned column tables).
