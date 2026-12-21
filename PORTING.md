# How this port works

SRB2 is a C game on SDL2, with a software renderer that draws into a memory buffer and an optional desktop-OpenGL renderer. A webOS TV is a Linux system with SDL2 and OpenGL ES, on a 32-bit ARM chip. So the port uses the software renderer, cross-compiles for the TV, and changes paths, input and a few defaults. It follows the same method as [openarena-webos](https://github.com/tolgakurtuluss/openarena-webos) and [sm64coopdx-webos](https://github.com/tolgakurtuluss/sm64coopdx-webos).

## 1. Cross-compiling: `scripts/build.sh`, `cmake/webos-toolchain.cmake`

The toolchain file points CMake at the [openlgtv buildroot-nc4 SDK](https://github.com/openlgtv/buildroot-nc4) (GCC for 32-bit ARM, softfp, and a glibc 2.12 sysroot, so the program loads on old TVs).

SRB2 needs libraries the TV doesn't have, so the build makes them as static libraries first:

| Library | Why | Notes |
|---|---|---|
| SDL Mixer X 2.6.0-1 (STJr's fork) | music and sound | OGG (stb_vorbis), FLAC and MP3 (dr_libs), WAV; zlib-licensed parts only, so no MIDI. Built with `-DSDL_strtokr=strtok_r`, as `SDL_strtokr` is newer than the SDL of some TVs |
| libpng 1.6.44 | screenshots | |
| curl 8.11.1 + OpenSSL 3.5 (from the SDK) | master server list, addon downloads | https only works with a CA list; the app ships certifi's `cacert.pem` |

Then SRB2 itself, with:

| Option | Why |
|---|---|
| `-DWEBOS_TV` | turns on every TV-only change in the patch |
| `-std=gnu17` | SRB2 2.2.15 is older than C23, the default of the SDK's GCC 16 (`false` as an enum value) |
| `-DSRB2_CONFIG_HWRENDER=OFF` | the OpenGL renderer needs desktop OpenGL |
| `-Wl,--disable-new-dtags -Wl,-rpath,$ORIGIN/lib` | loads the bundled SDL first. DT_RPATH, not RUNPATH, because webOS starts apps with `LD_LIBRARY_PATH` pointing at the TV's libraries, which beats RUNPATH |
| `-DOPENSSL_USE_STATIC_LIBS=ON` | OpenSSL 3 isn't on TVs |

## 2. The patch: `patches/srb2-webos.patch`

Almost everything is inside `#ifdef WEBOS_TV`.

### `src/sdl/webos.c`, `webos.h` (new)

- **Paths:** the app folder comes from `/proc/self/exe` and becomes `SRB2WADDIR`, where SRB2 looks for `srb2.pk3`. If `$HOME` can't be written, `<app>/userdata` is used. `stdout`/`stderr` go to `.srb2/stdout.log`.
- **SDL with a way back:** before `SDL_Init`, a marker file is written; once the window is up it's removed. If SDL-webOS fails to start, or the last start died with the marker still there, the game runs itself again with the TV's own SDL in `LD_PRELOAD` and remembers that in `use-tv-sdl`. Which SDL got loaded is read from `/proc/self/maps` (in a non-PIE program, `dladdr` on an SDL function only finds the program's own PLT entry).
- **Remote:** Back is Escape everywhere. While a level plays, the arrows are WASD, OK and Green jump, Red spins, Yellow and Blue are the camera keys. Each release matches what its press became, even if a menu opened in between.
- **Gamepads:** pads are opened through SDL's GameController layer, so buttons and axes have one layout on every pad. LG's virtual pads (USB ids 270e:270e and 270f:270f) are recognised.

### `src/sdl/i_video.c`

- GameController button and axis events are turned into the joystick events SRB2 already handles, in Xbox order (A B X Y LB RB Back Start LS RS; LX LY RX RY LT RT), which is what SRB2's default bindings expect. Raw joystick events from the same pad are dropped.
- 960x540 and 854x480 are added to the mode list. (0.1.0 used 640x360, but SRB2 scales menus and HUD by min(width/320, height/200), so that drew text at 1x.)
- After the window opens, text input is stopped (SDL starts it with the video; on a TV it opens LG's keyboard). SRB2 starts it again for chat, the console and text fields.
- `SDL_RenderSetVSync` is a weak symbol and only called when the TV's SDL has it.

### `src/sdl/i_system.c`

- The d-pad of a GameController pad is read as hat 1, which the menus and default bindings use.
- If joystick 1 is an LG virtual pad and a real pad is present, the real pad is used.
- No fork: on PC, SRB2 forks so the parent can report a crash. On webOS the app is stopped by its pid, and a forked child would keep running. The crash handler that writes `crash-log.txt` is installed in the one process instead.
- `SDL_Init` failures go to the SDL fallback above; `SDL_OpenURL` is weak.

### `src/r_textures.c`: the 32-bit ARM crash

SRB2 builds each texture in one memory block: pixels first, then the column and post tables. The tables started right after the pixels, so at any address. On x86 and 64-bit ARM that is fine; on 32-bit ARM the compiler stores several table fields with one `stm` instruction, which needs a 4-byte-aligned address, so loading the first level stopped with SIGBUS. The pixel part is now rounded up to 8 bytes. Found by running the ARM build under `qemu-arm`.

### `src/netcode/http-mserv.c`, `d_netfil.c`

Each curl handle gets `CURLOPT_CAINFO` set to the app's `cacert.pem`, since the TV has no CA store a static libcurl could use.

### Defaults (`screen.c`, `r_fps.c`, `d_netcmd.c`, `g_game.c`)

960x540 (menus and HUD at 2x, exactly half of 1080p, scaled up with nearest filtering), a 35 FPS cap (the game ticks at 35; interpolated frames cost too much CPU), fullscreen off (the window covers the TV anyway, and SDL fullscreen squeezed the picture on the TV), mouse off, and normal fire on the left trigger (SRB2's default axis for it is the right stick in this layout).

## 3. Game data

`srb2.pk3`, `zones.pk3`, `characters.pk3` and `music.pk3` come from the official `SRB2-v2215-Full.zip`, unchanged, so online servers accept them. `models.dat` and `models/` are left out: they are for the OpenGL renderer.

## 4. Packaging: `scripts/make-ipk.sh`

LG's `ares-package` makes the `.ipk` (hand-built packages fail the installer's check with "-5: ipk verified failed"). The script then opens it and checks the paths and control fields.

## 5. Checks

- `compat/check-compat.py` compares the program's libraries and functions with lists from 14 real LG firmware images. `--bundled` treats a library shipped in `lib/` as present and checks its own needs instead. CI checks both ways the game can start: with SDL-webOS (webOS 1.2 to 11) and on the TV's own SDL (webOS 5 and newer).
- Off-device, the ARM build runs under `qemu-arm` with a recent armel glibc and SDL's dummy video driver: `-warp 1` loads Greenflower Zone, screenshots show it drawn at 640x360, music is decoded, and an https request through curl verifies the server certificate with the bundled CA list. SDL-webOS itself can't start off a TV ("Failed to load webOS libraries"), which also exercised the fallback path.

The real TV, its speed, gamepads and the remote are tested by people with TVs.
