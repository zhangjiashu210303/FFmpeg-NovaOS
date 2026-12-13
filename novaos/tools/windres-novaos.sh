#!/bin/sh
# FFmpeg asks for a resource compiler on win64; NovaOS's loader ignores PE
# resources, so emit an empty COFF object to keep the archive rule happy.
out=""; prev=""
for a in "$@"; do
  if [ "$prev" = "-o" ]; then out="$a"; fi
  prev="$a"
done
[ -n "$out" ] || exit 0
exec clang --target=x86_64-pc-windows-msvc -x c -c /dev/null -o "$out"
