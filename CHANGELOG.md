# Changelog

## 0.1.2

- Fullscreen is off by default on the TV. The game window already covers the whole TV, and SDL's fullscreen mode drew the picture squeezed into part of the screen (found by Tolga with **Video Options > Fullscreen: No**). A config saved with fullscreen on is switched off once.

## 0.1.1

- Sharper picture with readable text: the game now draws at 960x540 instead of 640x360. SRB2 scales its menus and HUD by the smaller of width/320 and height/200, so 640x360 drew them at 1x, small and blurred once the TV stretched them. At 960x540 they are drawn at 2x, and 960x540 is exactly half of a 1920x1080 TV.
- The picture is scaled up with sharp pixels (nearest) instead of smoothed ones.
- A 0.1.0 config with 640x360 is moved to 960x540 once. 854x480 replaces 640x360 in Video Options as the lighter choice.
- Keys that come with an unknown scancode are read from their key symbol (arrows, OK, Back).
- The first key presses and every gamepad that shows up are written to `.srb2/stdout.log`, to find out what the remote sends on each TV.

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
