# Third-party code and data

This package puts together free software from other projects. Their license
texts are in the app's `licenses/` folder.

| Part | Where it comes from | License |
|---|---|---|
| Game | [Sonic Robo Blast 2](https://github.com/STJr/SRB2) 2.2.15 by Sonic Team Junior, tag `SRB2_release_2.2.15` | GPL-2.0-or-later (`LICENSE-SRB2-GPL-2.0.txt`) |
| Game data (`srb2.pk3`, `zones.pk3`, `characters.pk3`, `music.pk3`) | SRB2 2.2.15's official `SRB2-v2215-Full.zip`, unchanged | distributed by Sonic Team Junior under the terms in `LICENSE-SRB2-GPL-2.0.txt` and `README-SRB2.txt` |
| SDL2 (`lib/libSDL2-2.0.so.0`) | [webosbrew SDL-webOS](https://github.com/webosbrew/SDL-webOS) 2.30.12-webos.6 | zlib (`LICENSE-SDL2-zlib.txt`) |
| Music and sound decoding, built into the game | [SDL Mixer X](https://github.com/STJr/SDL-Mixer-X) 2.6.0-1 (STJr's fork), with stb_vorbis and dr_flac/dr_mp3 | zlib (`LICENSE-SDL-Mixer-X-zlib.txt`); stb_vorbis and dr_libs: public domain or MIT (`LICENSE-stb_vorbis.txt`, `LICENSE-dr_libs.txt`) |
| PNG screenshots, built into the game | [libpng](https://github.com/pnggroup/libpng) 1.6.44 | libpng license (`LICENSE-libpng.txt`) |
| Master server and addon downloads, built into the game | [curl](https://curl.se) 8.11.1 | curl license (`LICENSE-curl.txt`) |
| TLS, built into the game | OpenSSL 3.5 from the [openlgtv webOS SDK](https://github.com/openlgtv/buildroot-nc4) | Apache-2.0 (`LICENSE-OpenSSL-Apache-2.0.txt`) |
| `cacert.pem` | Mozilla's CA list as packaged by [certifi](https://github.com/certifi/python-certifi) 2026.11.20 | MPL-2.0 (`LICENSE-cacert-MPL-2.0.txt`) |
| webOS changes (`patches/`, `scripts/`, `webos/`, `cmake/`) | this repository | GPL-2.0-or-later, like the game (`LICENSE`) |
| `compat/` firmware symbol check | sm64coopdx-webos | see `compat/LICENSE-APACHE-2.0` |

The app icon is SRB2's own `srb2.png` from the SRB2 repository, scaled down.

Sonic Robo Blast 2 is a fan game. Sonic Team Junior is not affiliated with
SEGA or Sonic Team and claims no ownership of SEGA's intellectual property
(see `README-SRB2.txt`). This port is not made or endorsed by Sonic Team
Junior, SEGA, or LG.
