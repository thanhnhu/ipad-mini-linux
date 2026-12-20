#!/usr/bin/env bash
# Checks for the iPad2,7 (p107ap) port that need nothing of Apple's: run by
# .github/workflows/p107ap.yml and by hand.  Needs device-tree-compiler (dtc,
# fdtget), python3 and curl.
#
#   bash devices/a5/tools/ci/p107-check.sh
#   PREBUILT_DIR=dir-with-zImage-dtb bash devices/a5/tools/ci/p107-check.sh   (skip the download)
set -euo pipefail

A5="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
REPO="$(cd "$A5/../.." && pwd)"
cd "$A5"
OUT="${CHECK_OUT:-$A5/build/ci}"
mkdir -p "$OUT"
fail() { echo "FAIL: $*" >&2; exit 1; }
ok()   { echo "ok: $*"; }

echo "== syntax"
for f in cascadia "$REPO/cascadia" scripts/build-firmware.sh scripts/nand-dtb.sh scripts/p107-dtb.sh \
         tools/ios-ssh.sh tools/nand-volume/install-steps.sh initramfs/usr/bin/cascadia-board; do
    bash -n "$f" || fail "bash -n $f"
done
sh -n tools/second-monitor/display.sh || fail "sh -n display.sh"
python3 -m py_compile scripts/patch-ibec-upgrade.py scripts/make-pcless.py \
    scripts/extract-h4isp-firmware.py scripts/extract-sgx-firmware.py || fail "py_compile"
ok "scripts parse"

echo "== device trees"
dtc -q -I dts -O dtb -i dts -f dts/p107ap.dts -o "$OUT/p107ap.dtb"
dtc -q -I dts -O dtb -i dts -f dts/p107ap-nand-rw.dts -o "$OUT/p107ap-nand-rw.dtb"
model=$(fdtget "$OUT/p107ap.dtb" / model)
compat=$(fdtget "$OUT/p107ap.dtb" / compatible)
[ "$model" = "Apple iPad mini (iPad2,7)" ] || fail "model is '$model'"
case "$compat" in "apple,p105ap apple,p107ap "*) ;; *) fail "compatible is '$compat'" ;; esac
ok "p107ap.dtb: $model / $compat"
[ "$(fdtget "$OUT/p107ap-nand-rw.dtb" /soc@30000000/ppn@1200000 compatible)" = apple,s5l8940x-ppn ] || fail "nand tree: no ppn node"
[ "$(fdtget "$OUT/p107ap-nand-rw.dtb" /soc@30000000/flash-controller@1200000 status)" = disabled ] || fail "nand tree: raw controller on"
ok "p107ap-nand-rw.dtb: PPN controller on, raw one off"

# p107ap.dts is p105ap.dts with a new identity: nothing else may drift
changed=$(diff <(tr -d '\r' < dts/p105ap.dts) <(tr -d '\r' < dts/p107ap.dts) | grep -c '^[<>]' || true)
[ "$changed" -le 24 ] || fail "p107ap.dts differs from p105ap.dts in $changed lines (expected a handful)"
ok "p107ap.dts differs from p105ap.dts in $changed lines (identity and notes only)"

echo "== keys in build-firmware.sh"
python3 - <<'PY' || fail "key table"
import re, sys
s = open("scripts/build-firmware.sh").read()
m = re.search(r"p107\)(.*?);;", s, re.S)
assert m, "no p107 branch"
body = m.group(1)
for name, n in (("IBSS_IV", 32), ("IBSS_KEY", 64), ("IBEC_IV", 32), ("IBEC_KEY", 64), ("DTRE_IV", 32), ("DTRE_KEY", 64)):
    v = re.search(name + r'="([0-9a-f]+)"', body)
    assert v and len(v.group(1)) == n, name
assert 'ROOTFS_DMG="058-23932-023.dmg"' in body
print("p107 key block complete")
PY
ok "p107 firmware keys present, right lengths"

echo "== device tree into the release kernel"
if [ -z "${PREBUILT_DIR:-}" ]; then
    PREBUILT_DIR="$OUT/prebuilt"; mkdir -p "$PREBUILT_DIR"
    python3 - "$REPO/prebuilt/stable/a5.json" "$PREBUILT_DIR" <<'PY'
import hashlib, json, subprocess, sys
m = json.load(open(sys.argv[1]))
for f in m["files"]:
    if f["name"] in ("zImage-dtb", "nand-zImage-dtb"):
        out = f"{sys.argv[2]}/{f['name']}"
        subprocess.run(["curl", "-fsSL", "--retry", "3", "-o", out, f["url"]], check=True)
        got = hashlib.sha256(open(out, "rb").read()).hexdigest()
        assert got == f["sha256"], (f["name"], got)
        print("fetched", f["name"], f["size"], "bytes, sha256 ok")
PY
fi
mkdir -p output
for pair in "zImage-dtb:p107-dtb.sh" "nand-zImage-dtb:nand-dtb.sh"; do
    src=${pair%%:*}; script=${pair##*:}
    [ -f "$PREBUILT_DIR/$src" ] || { echo "skip: no $src"; continue; }
    cp "$PREBUILT_DIR/$src" output/zImage-dtb
    before=$(stat -c%s output/zImage-dtb)
    BOARD=p107 bash "scripts/$script" >/dev/null
    after=$(stat -c%s output/zImage-dtb)
    python3 - output/zImage-dtb <<'PY' || fail "tail of $src is not one whole device tree"
import struct, sys
d = open(sys.argv[1], "rb").read(); off = d.rfind(bytes.fromhex("d00dfeed"))
assert off > 0 and off + struct.unpack_from(">I", d, off + 4)[0] == len(d)
assert b"apple,p107ap" in d[off:], "the tail is not the iPad2,7 tree"
PY
    ok "$src: tree swapped ($before -> $after bytes)"
done
rm -f output/zImage-dtb
echo "all checks passed"
