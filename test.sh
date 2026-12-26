#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p build/cache
flags=(-swift-version 5 -module-cache-path "$PWD/build/cache")
swiftc "${flags[@]}" src/Flow.swift tests/Flow/main.swift -o build/flow-test
build/flow-test
swiftc "${flags[@]}" src/Voice.swift tests/Voice/main.swift -o build/voice-test
build/voice-test
if [[ ${1:-} == --ui ]]; then
    sources=()
    for file in src/*.swift; do
        if [[ ${file##*/} != main.swift ]]; then
            sources+=("$file")
        fi
    done
    swiftc "${flags[@]}" "${sources[@]}" tests/UI/main.swift -o build/ui-test
    build/ui-test
fi
