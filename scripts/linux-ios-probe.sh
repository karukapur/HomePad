#!/bin/sh
# Compile outside the checkout. Requires Meson, Ninja and an iPhoneOS SDK.
set -eu
src=$(cd "$1" && pwd)
test "$(git -C "$src" rev-parse HEAD)" = f97a5264a55344002222c26d5fa8732aac3c6f6c
work=$(mktemp -d)
echo "Probe output in $work"
sdk=$(xcrun --sdk iphoneos --show-sdk-path)
cat >"$work/ios.ini" <<CONFIG
[binaries]
c = ['$(xcrun --sdk iphoneos --find clang)', '-target', 'arm64-apple-ios16.0', '-isysroot', '$sdk']
ar = '$(xcrun --sdk iphoneos --find ar)'
strip = '$(xcrun --sdk iphoneos --find strip)'
[properties]
needs_exe_wrapper = true
[host_machine]
system = 'darwin'
cpu_family = 'aarch64'
cpu = 'arm64'
endian = 'little'
CONFIG
cd "$src"
meson setup "$work/build" --cross-file "$work/ios.ini" -Djit=false -Djit_emit=false
meson compile -C "$work/build" -j 4 ish:static_library ish_emu:static_library fakefs:static_library
cd "$work/build"
echo 'int main(void) { return 0; }' > dummy.c
xcrun --sdk iphoneos clang -target arm64-apple-ios16.0 dummy.c \
  -Wl,-u,_become_first_process,-u,_task_run_current,-u,_mount_root,-u,_fakefs,-u,_do_execve \
  libish.a libish_emu.a libfakefs.a -lsqlite3 -o hp-probe
file hp-probe
