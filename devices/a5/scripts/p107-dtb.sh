#!/usr/bin/env bash
# The iPad2,7's device tree, swapped into output/zImage-dtb (run in the build
# image from the a5 directory: ./cascadia a5 build does it when BOARD=p107 and
# the kernel is a prebuilt one).  dts/p107ap.dts is p105ap.dts with the
# iPad2,7's identity; the kernel is the iPad mini's, so "apple,p105ap" stays in
# its compatible list.
set -euo pipefail
cd "$(dirname "$0")/.."
Z=output/zImage-dtb
DTB=dtb/p107ap.dtb
mkdir -p dtb
rm -f "$DTB"
dtc -q -I dts -O dtb -f dts/p107ap.dts -o "$DTB"
for s in g_cdc.host_addr g_cdc.dev_addr; do
    LC_ALL=C grep -aFq "$s" "$DTB" || { echo "$s missing from the dtb bootargs" >&2; exit 1; }
done
python3 - "$Z" "$DTB" <<'PY'
import struct, sys
z, dtb = sys.argv[1], sys.argv[2]
d = open(z, 'rb').read()
off = d.rfind(bytes.fromhex('d00dfeed'))
assert off > 0, 'no DTB in ' + z
assert off + struct.unpack_from('>I', d, off + 4)[0] == len(d), 'the DTB is not the tail of ' + z
new = open(dtb, 'rb').read()
open(z, 'wb').write(d[:off] + new)
print('zImage-dtb: tree swapped (%d -> %d bytes)' % (len(d) - off, len(new)))
PY
