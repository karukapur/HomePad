#!/bin/bash
# Build only the pinned interpreter libraries. Work exclusively in a scratch tree.
set -euo pipefail
repo="$PWD"
rev=f97a5264a55344002222c26d5fa8732aac3c6f6c
test "$(git -C "$1" rev-parse HEAD)" = "$rev"
mkdir -p .build
work=$(mktemp -d "$repo/.build/linux.XXXXXXXX")
mkdir -p "$work/src" "$work/headers/HomePadLinux"
git -C "$1" archive "$rev" | tar -xf - -C "$work/src"
cd "$work"
# Never install process signal handlers. Restrict dispatch to getpid, uname and exit.
python3 - <<'PY'
from pathlib import Path
for name,needle,replacement in [
    ('init','    establish_signal_handlers();','    // HomePad fixed guest uses no host signals.'),
    ('calls','        unsigned syscall_num = cpu->regs[8];','''        unsigned syscall_num = cpu->regs[8];
        if (syscall_num != 172 && syscall_num != 160 && syscall_num != 93)
            do_exit(127 << 8);''')]:
    path=Path('src/kernel/'+name+'.c')
    s=path.read_text()
    assert s.count(needle)==1
    path.write_text(s.replace(needle,replacement))
PY
clang -target aarch64-linux-gnu -c "$repo/scripts/linux/guest.S" -o guest.o
python3 - <<'PY'
import struct,pathlib
data=pathlib.Path('guest.o').read_bytes()
table=struct.unpack_from('<Q',data,40)[0]
count=struct.unpack_from('<H',data,60)[0]
sections=[struct.unpack_from('<IIQQQQ',data,table+64*i) for i in range(count)]
section,=[s for s in sections if s[1]==1 and s[2]&4]
assert section[1]==1 and section[2]&4
code=data[section[4]:section[4]+section[5]]
header=struct.pack('<16sHHIQQQIHHHHHH', b'\x7fELF\2\1\1',2,183,1,0x400078,64,0,0,64,56,1,0,0,0)
segment=struct.pack('<IIQQQQQQ',1,5,0,0x400000,0x400000,120+len(code),120+len(code),65536)
pathlib.Path('guest.h').write_text('static const unsigned char guest[]={'+','.join(map(str,header+segment+code))+'};')
PY
echo 'int hp_linux_run(const char *directory);' >headers/HomePadLinux/HomePadLinux.h
echo 'module HomePadLinux { header "HomePadLinux.h" export * }' >headers/HomePadLinux/module.modulemap
sed -n '/^sdk=/,/^CONFIG$/p' "$repo/scripts/linux-ios-probe.sh" > cross.sh
source cross.sh
for platform in host ios; do
    flags=(-std=gnu11)
    options=(-Djit=false)
    if [[ "$platform" == ios ]]; then
        options+=(--cross-file "$work/ios.ini")
        flags+=(-target arm64-apple-ios16.0 -isysroot "$sdk")
    fi
    meson setup "$platform" src "${options[@]}" -Djit_emit=false
    meson compile -C "$platform" -j 4 ish:static_library ish_emu:static_library fakefs:static_library
    clang "${flags[@]}" -I. -Isrc -I"$platform" -I"$platform/vdso/arm64" -Isrc/vdso/arm64 -D_XOPEN_SOURCE=700 -D_DARWIN_C_SOURCE -DENGINE_ASBESTOS=1 -DGUEST_ARM64=1 -DLOG_HANDLER_DPRINTF=1 -c "$repo/scripts/linux/bridge.c" -o "$platform/bridge.o"
    libs=("$platform/bridge.o" "$platform/libish.a" "$platform/libish_emu.a" "$platform/libfakefs.a")
    if [[ "$platform" == host ]]; then
        mkdir root
        echo '#include "headers/HomePadLinux/HomePadLinux.h"
#include <stdio.h>
int main(void){int code=hp_linux_run("root"); printf("HomePad returned %d\n",code);return code!=(42<<8)||hp_linux_run("root")!=-2;}' > test.c
        clang test.c "${libs[@]}" -lsqlite3 -o check
        ./check
    else
        xcrun libtool -static -o libHomePadLinux.a "${libs[@]}"
    fi
done
mkdir -p "$repo/LocalEngines"
xcodebuild -create-xcframework -library libHomePadLinux.a -headers headers -output "$repo/LocalEngines/HomePadLinux.xcframework"
