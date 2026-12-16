#!/bin/sh
# Run against an external LinuxRunner Meson build with jit and jit_emit off.
set -eu
root=$(mktemp -d)
trap 'rm -rf "$root"' EXIT
mkdir "$root/dev" "$root/proc" "$root/tmp"
clang -target aarch64-linux-gnu -x assembler -c -o "$root/probe.o" - <<'ASM'
.global _start
_start:
 mov x0, #1
 adr x1, msg
 mov x2, #8
 mov x8, #64
 svc #0
 mov x0, #0
 mov x8, #93
 svc #0
msg: .ascii "PadDock\n"
ASM
# A single read/execute ELF segment for this fixed 8-instruction test.
python3 - "$root" <<'PY'
import pathlib, struct, sys
root = pathlib.Path(sys.argv[1])
obj = (root / 'probe.o').read_bytes()
offset = obj.index(b'PadDock\n')
code = obj[offset-32:offset+8]
header = struct.pack('<16sHHIQQQIHHHHHH', b'\x7fELF\2\1\1', 2,183,1,0x400078,64,0,0,64,56,1,0,0,0)
segment = struct.pack('<IIQQQQQQ', 1,5,0,0x400000,0x400000,160,160,65536)
(root / 'probe').write_bytes(header + segment + code)
PY
chmod 755 "$root/probe"
output=$("$1" -r "$root" /probe)
test "$output" = PadDock
echo "$output"
