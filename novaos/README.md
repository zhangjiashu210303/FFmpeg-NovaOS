# FFmpeg for NovaOS

FFmpeg running natively on **NovaOS**, a UEFI-booted hobby OS with a Win32-shaped
userland. The binaries are ordinary PE32+ images: NovaOS's loader maps them like
Windows would, and a kernel-side shim implements the Win32 entry points they use.

No FFmpeg source was rewritten to make this work. Everything platform-specific
lives in `novaos/` (build glue) plus an external freestanding C runtime,
[`novaos-crt`](https://github.com/) — a few thousand lines of libc that talk to
the kernel's `kernel32` surface instead of the MSVC CRT.

## Status

| Component | State |
| --- | --- |
| `ffprobe.exe` | **works** — see output below |
| `ffmpeg.exe` | not built yet (encoders + muxers not enabled) |
| demuxers | `image2` |
| decoders | `mjpeg`, `png`, `rawvideo` |
| protocol | `file` |
| network / threads / asm | disabled |

Verified inside QEMU/OVMF on NovaOS:

```
run FFPROBE.EXE sample.jpg
ffprobe version git-2026-12-13-e061d2c ...
Input #0, image2, from 'sample.jpg':
  Duration: 00:00:00.04, start: 0.000000, bitrate: 27401 kb/s
  Stream #0:0: Video: mjpeg (Baseline), yuvj420p(pc, bt470bg/unknown/unknown),
                  1600x1200 [SAR 1:1 DAR 4:3], 25 fps, 25 tbr, 25 tbn
```

## Building

```sh
export NOVACRT=/path/to/novaos-crt      # novacrt.lib + kernel32.lib
export NOVAOS_LIBS=/path/to/novaos/libs # kernel import libs (novamath.lib, ...)
./novaos/build.sh
```

Output: `ffprobe.exe`, statically linked with `/NODEFAULTLIB`.

## What the platform layer has to provide

FFmpeg's portable code assumes a C library. NovaOS has none, so `novaos-crt`
implements the subset `libav*` actually calls:

- `stdio`: buffered `FILE`, `fopen/fread/fwrite/fseek/ftell`, `printf` with
  `%f/%e/%g`, `sscanf`, `setvbuf`
- `stdlib`: size-class `malloc/free`, `realloc`, `calloc`, `qsort`, `bsearch`
- aligned allocation: `posix_memalign`, `_aligned_malloc`, `_aligned_free`,
  `_aligned_realloc`
- `math`: `expf/logf/powf/sinf/...`, `lldexp`, `scalbn`, Bessel `_j0/_j1` (for
  swscale's Lanczos setup)
- wide-character path helpers (`_wfopen`, `_wstat64`, `_wsopen`, `GetFullPathNameW`)
- `strerror`, `errno`, `time`, `signal`

Three non-obvious fixes were required; each is documented in the parent project's
`CRASH-ANALYSIS.md`:

1. **TLS** — PE images without a TLS directory still need their `.tls` section
   registered, otherwise Rust-managed threads abort with
   `current thread handle already set`.
2. **Aligned allocation mismatch** — with `HAVE_ALIGNED_MALLOC=1` and
   `ALIGN=16`, `av_malloc` goes through `posix_memalign` while `av_free` calls
   `_aligned_free`. If `posix_memalign` takes a plain-`malloc` shortcut it never
   writes the back-offset header, and `_aligned_free` reads a free-list pointer
   instead — a `PAGE_FAULT` at `0xfffffffffffc0000`. Every aligned entry point
   now shares one layout: `[block][back][size][payload]`.
3. **No threads** — `avpriv_slicethread_execute2` needs a `return` after
   `av_assert0(0)`; with `NDEBUG` the assert expands to nothing and clang
   rejects the non-void function.

## Layout

```
novaos/build.sh          configure + make wrapper
novaos/tools/cc-novaos.sh      clang cross wrapper (no host libc)
novaos/tools/ar-novaos.sh      `ar rc` -> llvm-lib
novaos/tools/windres-novaos.sh empty COFF object for the .rc rule
```

## Why not just link a libc

NovaOS has no `ntdll`, no `kernel32.dll`, no CRT DLL. The kernel exports a
couple hundred Win32 functions directly into the image's import table, and the
`novacrt` static library supplies everything above that. That keeps each binary
self-contained: `ffprobe.exe` is 1.5 MB and depends only on the kernel.
