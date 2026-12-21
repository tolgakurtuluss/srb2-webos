#!/bin/bash
# Builds Sonic Robo Blast 2 for LG webOS TVs and packages it as an .ipk.
#
# Usage: scripts/build.sh            (work dir: ./work, output: ./dist)
# Needs: git, curl, cmake, make, python3 (+ pip), unzip, node + npm (for ares-package).
set -euo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd)
WORK=${WORK:-$ROOT/work}
DIST=${DIST:-$ROOT/dist}
JOBS=${JOBS:-$(nproc)}

# ---- pinned versions ------------------------------------------------------
SRB2_REPO=https://github.com/STJr/SRB2
SRB2_REF=8701ef41f617c06e23a7b8ccd2199c160c5d1dd1     # tag SRB2_release_2.2.15
SRB2_DATA_URL=https://github.com/STJr/SRB2/releases/download/SRB2_release_2.2.15/SRB2-v2215-Full.zip
SRB2_DATA_SHA256=3eda3080ab87940fca5e4dcd22b8e041dc1d9e65bfe9177bff68383e9bd58a10
MIXERX_REPO=https://github.com/STJr/SDL-Mixer-X.git
MIXERX_REF=2.6.0-1                                     # what SRB2 2.2.15 uses
LIBPNG_REPO=https://github.com/pnggroup/libpng.git
LIBPNG_REF=v1.6.44
CURL_URL=https://github.com/curl/curl/releases/download/curl-8_11_1/curl-8.11.1.tar.xz
CURL_SHA256=c7ca7db48b0909743eaef34250da02c19bc61d4f1dcedd6603f109409536ab56
CERTIFI_VERSION=2026.11.20                             # Mozilla's CA list, for https
CERTIFI_SHA256=7422df25243767b9877031a2248cb14d09ddac9beee846f4cef3d5c9191d488f
SDK_TAG=2026.11-webos
SDK_URL=https://github.com/openlgtv/buildroot-nc4/releases/download/$SDK_TAG/arm-webos-linux-gnueabi_sdk-buildroot-x86_64.tar.gz
# webosbrew's SDL-webOS (the SDL that Moonlight TV ships), bundled in the app
SDL_WEBOS_TAG=release-2.30.12-webos.6
SDL_WEBOS_URL=https://github.com/webosbrew/SDL-webOS/releases/download/$SDL_WEBOS_TAG/SDL2-2.30.12-webos.tar.gz
SDL_WEBOS_SHA256=63dc9ea268bdf64801fce5e0c19585ee6aaf79f0b08486c853c47f922385c698
# ---------------------------------------------------------------------------

mkdir -p "$WORK/src" "$DIST"
fetch() { # repo ref dir
  if [ ! -d "$3/.git" ]; then
    git init -q "$3"
    git -C "$3" remote add origin "$1"
  fi
  git -C "$3" fetch -q --depth 1 origin "$2"
  git -C "$3" checkout -q -f FETCH_HEAD
  git -C "$3" clean -fdq
}
download() { # url sha256 file
  if [ ! -f "$3" ] || ! echo "$2  $3" | sha256sum -c --quiet - 2>/dev/null; then
    curl -fL -o "$3" "$1"
    echo "$2  $3" | sha256sum -c -
  fi
}

echo "==> webOS SDK ($SDK_TAG)"
SDK=$WORK/arm-webos-linux-gnueabi_sdk-buildroot
SYSROOT=$SDK/arm-webos-linux-gnueabi/sysroot
if [ ! -x "$SDK/bin/arm-webos-linux-gnueabi-gcc" ]; then
  curl -fL -o "$WORK/sdk.tar.gz" "$SDK_URL"
  tar xzf "$WORK/sdk.tar.gz" -C "$WORK"
  rm -f "$WORK/sdk.tar.gz"
  "$SDK/relocate-sdk.sh"
fi
TOOLCHAIN=(-DCMAKE_TOOLCHAIN_FILE="$ROOT/cmake/webos-toolchain.cmake" -DWEBOS_SDK="$SDK"
           -DCMAKE_BUILD_TYPE=Release)
PREFIX=$WORK/prefix

echo "==> SDL-webOS ($SDL_WEBOS_TAG)"
SDL_WEBOS=$WORK/sdl-webos
if [ ! -f "$SDL_WEBOS/lib/libSDL2-2.0.so.0" ]; then
  download "$SDL_WEBOS_URL" "$SDL_WEBOS_SHA256" "$WORK/sdl-webos.tar.gz"
  rm -rf "$SDL_WEBOS" && mkdir -p "$SDL_WEBOS"
  tar xzf "$WORK/sdl-webos.tar.gz" -C "$SDL_WEBOS"
fi

echo "==> SRB2 2.2.15 game data"
DATA=$WORK/srb2-data
if [ ! -f "$DATA/srb2.pk3" ]; then
  download "$SRB2_DATA_URL" "$SRB2_DATA_SHA256" "$WORK/SRB2-v2215-Full.zip"
  rm -rf "$DATA" && mkdir -p "$DATA"
  # only the data and the license texts; the Windows program and DLLs stay out
  unzip -q -o "$WORK/SRB2-v2215-Full.zip" srb2.pk3 characters.pk3 zones.pk3 music.pk3 \
    LICENSE.txt LICENSE-3RD-PARTY.txt README.txt -d "$DATA"
fi

echo "==> CA certificates (certifi $CERTIFI_VERSION)"
CACERT=$WORK/cacert.pem
if [ ! -s "$CACERT" ]; then
  mkdir -p "$WORK/certifi"
  python3 -m pip download -q --no-deps "certifi==$CERTIFI_VERSION" -d "$WORK/certifi"
  WHL=$(ls "$WORK"/certifi/certifi-"$CERTIFI_VERSION"-*.whl)
  echo "$CERTIFI_SHA256  $WHL" | sha256sum -c -
  python3 -I -c 'import sys,zipfile;z=zipfile.ZipFile(sys.argv[1]);open(sys.argv[2],"wb").write(z.read("certifi/cacert.pem"));open(sys.argv[3],"wb").write(z.read(next(n for n in z.namelist() if n.endswith("/LICENSE"))))' \
    "$WHL" "$CACERT" "$WORK/certifi/LICENSE"
fi

echo "==> SDL Mixer X $MIXERX_REF (static: OGG, FLAC, MP3, WAV)"
fetch "$MIXERX_REPO" "$MIXERX_REF" "$WORK/src/mixerx"
if [ ! -f "$PREFIX/lib/libSDL2_mixer_ext.a" ]; then
  # SDL_strtokr is SDL 2.0.12+; the TV's own SDL (the fallback) can be older
  cmake -S "$WORK/src/mixerx" -B "$WORK/build-mixerx" "${TOOLCHAIN[@]}" -DCMAKE_INSTALL_PREFIX="$PREFIX" \
    -DCMAKE_C_FLAGS="-DSDL_strtokr=strtok_r" \
    -DSDL_MIXER_X_STATIC=ON -DSDL_MIXER_X_SHARED=OFF -DUSE_SYSTEM_SDL2=ON -DUSE_SYSTEM_AUDIO_LIBRARIES=OFF \
    -DMIXERX_ENABLE_LGPL=OFF -DMIXERX_ENABLE_GPL=OFF \
    -DUSE_OGG_VORBIS=ON -DUSE_OGG_VORBIS_STB=ON -DUSE_FLAC=OFF -DUSE_DRFLAC=ON -DUSE_MP3_DRMP3=ON \
    -DUSE_OPUS=OFF -DUSE_WAVPACK=OFF -DUSE_GME=OFF -DUSE_MODPLUG=OFF -DUSE_XMP=OFF -DUSE_MIDI=OFF \
    -DUSE_CMD=OFF -DUSE_FFMPEG=OFF -DUSE_PXTONE=OFF -DBUILD_EXAMPLES=OFF >/dev/null
  cmake --build "$WORK/build-mixerx" -j"$JOBS"
  cmake --install "$WORK/build-mixerx" >/dev/null
fi

echo "==> libpng $LIBPNG_REF (static)"
fetch "$LIBPNG_REPO" "$LIBPNG_REF" "$WORK/src/libpng"
if [ ! -f "$PREFIX/lib/libpng16.a" ]; then
  cmake -S "$WORK/src/libpng" -B "$WORK/build-png" "${TOOLCHAIN[@]}" -DCMAKE_INSTALL_PREFIX="$PREFIX" \
    -DCMAKE_POSITION_INDEPENDENT_CODE=ON -DPNG_SHARED=OFF -DPNG_STATIC=ON -DPNG_TESTS=OFF -DPNG_TOOLS=OFF \
    -DPNG_ARM_NEON=off >/dev/null
  cmake --build "$WORK/build-png" -j"$JOBS"
  cmake --install "$WORK/build-png" >/dev/null
fi

echo "==> libcurl 8.11.1 (static, http/https with OpenSSL from the SDK)"
if [ ! -f "$PREFIX/lib/libcurl.a" ]; then
  download "$CURL_URL" "$CURL_SHA256" "$WORK/curl.tar.xz"
  rm -rf "$WORK/src/curl" && mkdir -p "$WORK/src/curl"
  tar xJf "$WORK/curl.tar.xz" -C "$WORK/src/curl" --strip-components=1
  cmake -S "$WORK/src/curl" -B "$WORK/build-curl" "${TOOLCHAIN[@]}" -DCMAKE_INSTALL_PREFIX="$PREFIX" \
    -DCMAKE_POSITION_INDEPENDENT_CODE=ON -DBUILD_SHARED_LIBS=OFF -DBUILD_STATIC_LIBS=ON \
    -DBUILD_CURL_EXE=OFF -DBUILD_TESTING=OFF -DHTTP_ONLY=ON -DCURL_USE_OPENSSL=ON -DOPENSSL_USE_STATIC_LIBS=ON \
    -DCURL_USE_LIBPSL=OFF -DCURL_USE_LIBSSH2=OFF -DUSE_LIBIDN2=OFF -DUSE_NGHTTP2=OFF -DCURL_BROTLI=OFF \
    -DCURL_ZSTD=OFF -DENABLE_THREADED_RESOLVER=ON -DCURL_CA_BUNDLE=none -DCURL_CA_PATH=none \
    -DCURL_DISABLE_LDAP=ON -DENABLE_CURL_MANUAL=OFF -DBUILD_LIBCURL_DOCS=OFF >/dev/null
  cmake --build "$WORK/build-curl" -j"$JOBS"
  cmake --install "$WORK/build-curl" >/dev/null
fi

echo "==> SRB2 sources"
fetch "$SRB2_REPO" "$SRB2_REF" "$WORK/src/srb2"
git -C "$WORK/src/srb2" apply "$ROOT/patches/srb2-webos.patch"

echo "==> build for armv7 (softfp)"
BUILD=$WORK/build-srb2
# -std=gnu17: SRB2 2.2.15 predates C23, the SDK's GCC 16 default.
# DT_RPATH $ORIGIN/lib (not RUNPATH): webOS starts apps with LD_LIBRARY_PATH
# set to the TV's libraries, and RUNPATH would come after it.
cmake -S "$WORK/src/srb2" -B "$BUILD" "${TOOLCHAIN[@]}" \
  -DCMAKE_FIND_ROOT_PATH="$PREFIX" -DCMAKE_PREFIX_PATH="$PREFIX" \
  -DCMAKE_C_FLAGS="-std=gnu17 -DWEBOS_TV" \
  -DCMAKE_EXE_LINKER_FLAGS="-Wl,--disable-new-dtags -Wl,-rpath,\$ORIGIN/lib" \
  -DOPENSSL_USE_STATIC_LIBS=ON \
  -DSRB2_CONFIG_HWRENDER=OFF -DSRB2_CONFIG_USE_GME=OFF -DSRB2_SDL2_EXE_NAME=srb2 \
  -DPNG_LIBRARY="$PREFIX/lib/libpng16.a" -DPNG_PNG_INCLUDE_DIR="$PREFIX/include" \
  -DZLIB_LIBRARY="$SYSROOT/usr/lib/libz.so" \
  -DCURL_DIR="$PREFIX/lib/cmake/CURL" -DSDL2_mixer_ext_DIR="$PREFIX/lib/cmake/SDL2_mixer_ext" >/dev/null
cmake --build "$BUILD" -j"$JOBS"

echo "==> package"
SDL_WEBOS="$SDL_WEBOS" CACERT="$CACERT" CERTIFI_LICENSE="$WORK/certifi/LICENSE" \
  "$ROOT/scripts/make-ipk.sh" "$BUILD/bin/srb2" "$DATA" "$ROOT/webos" "$SDK" "$DIST" "$WORK/src"
