#!/bin/sh
# Cross-compile C for NovaOS: PE32+ / x86_64-pc-windows-msvc, no MSVC CRT.
# All libc entry points come from novacrt (see novaos-crt/), so the compiler
# must not pull in headers or builtins from a host libc.
CLANGINC=$(clang -print-resource-dir)/include
NOVACRT=${NOVACRT:-/workspace/novaos-crt}
exec clang --target=x86_64-pc-windows-msvc -nostdinc -fno-builtin -fno-stack-protector \
     -I"$NOVACRT/include" -I"$CLANGINC" "$@"
