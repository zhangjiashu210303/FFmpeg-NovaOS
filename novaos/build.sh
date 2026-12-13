#!/bin/sh
# Build FFmpeg for NovaOS (PE32+, x86_64, no MSVC CRT).
#
# Requires:
#   - clang / lld-link / llvm-lib / llvm-dlltool (LLVM 18 tested)
#   - NOVACRT: the freestanding C runtime (novacrt.lib, kernel32.lib)
#   - novaos-egui/libs on LIBPATH: the kernel's Win32 import libraries
#
# Usage: NOVACRT=/path/to/novaos-crt ./novaos/build.sh [extra configure args]
set -e
here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$here/.." && pwd)
NOVACRT=${NOVACRT:-/workspace/novaos-crt}
LIBS=${NOVAOS_LIBS:-/workspace/novaos-egui/libs}
CC="$here/tools/cc-novaos.sh"

cd "$root"
./configure \
  --target-os=win64 --arch=x86_64 --enable-cross-compile \
  --cc="$CC" --cxx="$CC" --ld=lld-link --ar="$here/tools/ar-novaos.sh" --nm=llvm-nm \
  --disable-x86asm --disable-asm --disable-everything \
  --enable-ffprobe \
  --enable-demuxer=image2 \
  --enable-decoder=mjpeg,png,rawvideo \
  --enable-parser=mjpeg,png \
  --enable-protocol=file \
  --disable-network --disable-pthreads --disable-w32threads \
  --disable-autodetect --disable-doc --disable-debug \
  --extra-cflags="-O2" \
  --extra-ldflags="/NODEFAULTLIB /SUBSYSTEM:CONSOLE /ENTRY:mainCRTStartup /LIBPATH:$NOVACRT/lib /LIBPATH:$LIBS" \
  --extra-libs="$NOVACRT/lib/novacrt.lib kernel32.lib novamath.lib" \
  "$@"

# FFmpeg's win64 rules call windres; NovaOS ignores PE resources.
sed -i "s|^WINDRES=.*|WINDRES=$here/tools/windres-novaos.sh|" ffbuild/config.mak
sed -i "s|^ARFLAGS=.*|ARFLAGS=rc|" ffbuild/config.mak

make -j"$(nproc)"
echo "built: $root/ffprobe.exe"
