#!/bin/bash
# Build with installed Apple tools only. Run from the checkout root.
set -euo pipefail
rev=4a32c88fe947583bd873da67a441138944e690a8
root="$PWD/.build/llama"
mkdir -p "$root"
src="${LLAMA_SOURCE:-$root/source}"
if [[ ! -d "$src/.git" ]]; then
    git init -q "$src"
    git -C "$src" fetch --depth 1 https://github.com/ggml-org/llama.cpp.git "$rev"
    git -C "$src" checkout -q --detach FETCH_HEAD
fi
test "$(git -C "$src" rev-parse HEAD)" = "$rev"
test -z "$(git -C "$src" status --porcelain --untracked-files=normal)"
args=()
for sdk in macosx iphoneos iphonesimulator; do
    flags=()
    if [[ "$sdk" == macosx ]]; then
        flags+=(-DCMAKE_OSX_DEPLOYMENT_TARGET=14.0)
    else
        flags+=(-DCMAKE_SYSTEM_NAME=iOS -DCMAKE_OSX_DEPLOYMENT_TARGET=16.0)
    fi
    build="$root/$sdk"
    cmake -S "$src" -B "$build" -DCMAKE_BUILD_TYPE=Release -DCMAKE_OSX_ARCHITECTURES=arm64 \
        -DCMAKE_OSX_SYSROOT="$(xcrun --sdk "$sdk" --show-sdk-path)" "${flags[@]}" \
        -DBUILD_SHARED_LIBS=OFF -DLLAMA_BUILD_COMMON=OFF -DLLAMA_BUILD_EXAMPLES=OFF \
        -DLLAMA_BUILD_SERVER=OFF -DLLAMA_BUILD_TOOLS=OFF -DLLAMA_BUILD_TESTS=OFF \
        -DLLAMA_BUILD_APP=OFF -DLLAMA_BUILD_MTMD=OFF -DGGML_NATIVE=OFF -DGGML_OPENMP=OFF \
        -DGGML_METAL=ON -DGGML_METAL_EMBED_LIBRARY=ON -DGGML_BLAS=ON -DGGML_RPC=OFF \
        -DGGML_BACKEND_DL=OFF -DGGML_CPU_KLEIDIAI=OFF -DGGML_CCACHE=OFF
    cmake --build "$build" --target llama -j 5
    mkdir -p "$build/headers"
    cp "$src/include/llama.h" "$src/ggml/include/"*.h "$build/headers/"
    echo 'module llama { header "llama.h" export * }' >"$build/headers/module.modulemap"
    archives=()
    while IFS= read -r archive; do archives+=("$archive"); done < <(find "$build/ggml" "$build/src" -name '*.a' | sort)
    xcrun libtool -static -o "$build/libllama.a" "${archives[@]}"
    args+=(-library "$build/libllama.a" -headers "$build/headers")
done
out=$(mktemp -d "$root/stage-XXXXXXXX")
xcodebuild -create-xcframework "${args[@]}" -output "$out/llama.xcframework"
test ! -e LocalEngines/llama.xcframework || { echo "Existing engine preserved. New build at $out"; exit 1; }
mkdir -p LocalEngines
mv "$out/llama.xcframework" LocalEngines/
