#!/bin/bash
# make-ipk.sh <srb2 binary> <game data dir> <webos meta dir> <sdk dir> <out dir> <sources dir>
# Env: SDL_WEBOS (SDL-webOS install dir), CACERT (cacert.pem), CERTIFI_LICENSE.
# Stages the app folder and packs it with LG's own packager (ares-package),
# so the .ipk has the layout webOS' installer verifies
# (usr/palm/packages/<id>/packageinfo.json, webOS control fields, ar format).
set -euo pipefail
BIN=$1; DATA=$2; META=$3; SDK=$4; OUT=$5; SRC=$6
ROOT=$(cd "$(dirname "$0")/.." && pwd)
ARES_VERSION=${ARES_VERSION:-3.2.6}
ARES_DIR=${ARES_DIR:-${WORK:-$ROOT/work}/ares}
: "${SDL_WEBOS:?}" "${CACERT:?}" "${CERTIFI_LICENSE:?}"

APPID=$(python3 -c 'import json,sys;print(json.load(open(sys.argv[1]))["id"])' "$META/appinfo.json")
VER=$(python3 -c 'import json,sys;print(json.load(open(sys.argv[1]))["version"])' "$META/appinfo.json")

if [ ! -x "$ARES_DIR/node_modules/.bin/ares-package" ]; then
  mkdir -p "$ARES_DIR"
  (cd "$ARES_DIR" && npm init -y >/dev/null && npm install --no-audit --no-fund "@webos-tools/cli@$ARES_VERSION" >/dev/null)
fi

STAGE=${STAGE_DIR:-$(mktemp -d)}
trap 'rm -rf "$STAGE"' EXIT
APPDIR=$STAGE/$APPID
rm -rf "$APPDIR"
mkdir -p "$APPDIR/lib"

STRIP=$SDK/bin/arm-webos-linux-gnueabi-strip
"$STRIP" -o "$APPDIR/srb2" "$BIN"
chmod 755 "$APPDIR/srb2"
cp "$META/appinfo.json" "$META/icon.png" "$META/largeIcon.png" "$APPDIR/"

# SDL-webOS, found first through the game's DT_RPATH ($ORIGIN/lib)
cp -L "$SDL_WEBOS/lib/libSDL2-2.0.so.0" "$APPDIR/lib/"
# Mozilla's CA list for https (master server, addon downloads)
cp "$CACERT" "$APPDIR/cacert.pem"

# SRB2 2.2.15 game data, unchanged (servers check these files)
for f in srb2.pk3 zones.pk3 characters.pk3 music.pk3; do cp "$DATA/$f" "$APPDIR/"; done

# licenses
L=$APPDIR/licenses
mkdir -p "$L"
cp "$DATA/LICENSE.txt" "$L/LICENSE-SRB2-GPL-2.0.txt"
cp "$DATA/LICENSE-3RD-PARTY.txt" "$L/LICENSE-SRB2-3RD-PARTY.txt"
cp "$DATA/README.txt" "$L/README-SRB2.txt"
cp "$SDL_WEBOS/share/licenses/SDL2/LICENSE.txt" "$L/LICENSE-SDL2-zlib.txt"
cp "$SRC/mixerx/SDL2_mixer_ext.License.txt" "$L/LICENSE-SDL-Mixer-X-zlib.txt"
sed -n '/^This software is available under 2 licenses/,$p' "$SRC/mixerx/src/codecs/stb_vorbis/stb_vorbis.h" > "$L/LICENSE-stb_vorbis.txt"
cp "$SRC/mixerx/src/codecs/dr_libs/LICENSE" "$L/LICENSE-dr_libs.txt"
cp "$SRC/libpng/LICENSE" "$L/LICENSE-libpng.txt"
cp "$SRC/curl/COPYING" "$L/LICENSE-curl.txt"
cp "$ROOT/compat/LICENSE-APACHE-2.0" "$L/LICENSE-OpenSSL-Apache-2.0.txt"
cp "$CERTIFI_LICENSE" "$L/LICENSE-cacert-MPL-2.0.txt"
cp "$ROOT/LICENSE" "$L/LICENSE-srb2-webos-GPL-2.0.txt"
cp "$ROOT/THIRD_PARTY.md" "$L/THIRD_PARTY.md"
for f in "$L"/*; do [ -s "$f" ] || { echo "ERROR: empty license file $f" >&2; exit 1; }; done

mkdir -p "$OUT"
IPK=$OUT/${APPID}_${VER}_arm.ipk
rm -f "$IPK"
"$ARES_DIR/node_modules/.bin/ares-package" --no-minify -o "$OUT" "$APPDIR"
test -f "$IPK"

# sanity checks on what the installer will see
python3 - "$IPK" "$APPID" <<'PY'
import sys, tarfile, io, os
ipk, appid = sys.argv[1], sys.argv[2]
with open(ipk, 'rb') as f:
    assert f.read(8) == b'!<arch>\n', 'not an ar archive'
    members = {}
    while True:
        h = f.read(60)
        if len(h) < 60:
            break
        name = h[:16].decode().strip().rstrip('/'); size = int(h[48:58])
        members[name] = (f.tell(), size)
        f.seek(size + (size & 1), 1)
    assert list(members) == ['debian-binary', 'control.tar.gz', 'data.tar.gz'], members.keys()
    def member(n):
        off, size = members[n]; f.seek(off); return f.read(size)
    ctrl = tarfile.open(fileobj=io.BytesIO(member('control.tar.gz'))).extractfile('control').read().decode()
    assert 'webOS-Package-Format-Version' in ctrl, ctrl
    data = tarfile.open(fileobj=io.BytesIO(member('data.tar.gz')))
    names = data.getnames()
app = f'usr/palm/applications/{appid}/'
for need in (f'usr/palm/packages/{appid}/packageinfo.json', app + 'appinfo.json', app + 'srb2',
             app + 'lib/libSDL2-2.0.so.0', app + 'cacert.pem', app + 'srb2.pk3', app + 'zones.pk3',
             app + 'characters.pk3', app + 'music.pk3', app + 'licenses/LICENSE-SRB2-GPL-2.0.txt'):
    assert need in names, need
exe = data.getmember(app + 'srb2')
assert exe.mode & 0o111, 'srb2 is not executable'
print('ipk ok:', len(names), 'entries,', os.path.getsize(ipk) // (1024 * 1024), 'MB')
PY
ls -la "$IPK"
