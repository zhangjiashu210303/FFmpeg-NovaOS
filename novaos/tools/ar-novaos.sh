#!/bin/sh
# Unix-style `ar rc out.a objs...` shim over llvm-lib.
if [ "$1" = "rc" ] || [ "$1" = "r" ] || [ "$1" = "q" ]; then shift; fi
out="$1"; shift
exec llvm-lib "/OUT:$out" "$@"
