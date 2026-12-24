#!/bin/zsh
# Çekirdeği gerçek beslemelerle dener. Çeviriyi de görmek için: ./test.sh --ceviri
set -e
cd "$(dirname "$0")"; mkdir -p build
swiftc -swift-version 5 -target arm64-apple-macosx26.4 Ortak/*.swift Cekirdek/*.swift Testler/main.swift -o build/test
./build/test "$@"
