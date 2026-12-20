# REA + Ghidra for the iBEC (Linux arm64 host)

REA's Ghidra provider on a Windows host cannot open a raw ARM image. On Linux it can.
`Dockerfile` builds an isolated image (nothing is installed on the host): JDK 25,
Ghidra 12.2, Ghidra's decompiler built from the sources in the release for
linux/arm64 (the release ships only x86_64 binaries; the Makefile needs
`ARCH_TYPE=` to drop `-m32`), and REA 6.9.0.

```sh
docker build -f Dockerfile -t rea-ghidra2 .
# the decrypted iBEC (build/firmware/iBEC.dec): file offset 0 is mapped at 0x9ff00000
docker run --rm -v "$PWD/data:/work/data" rea-ghidra2 \
  rea decompile /work/data/iBEC.bin 0x9ff29719 \
  --target-format raw-binary --architecture arm --entry-point 0x9ff00000
```

One command takes about 50 s (Ghidra imports and analyses the image each time).
Thumb-only images are listed as unsupported by REA, but a call with the Thumb address
(odd) decompiled a sensible function in the test; check each result against a
Capstone `CS_MODE_THUMB` disassembly before trusting it.
