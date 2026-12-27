#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."
moon build

bin="_build/native/debug/build/cmd/main/main.exe"

echo "== valid playlist =="
"$bin" examples/valid.m3u8

echo
echo "== invalid playlist (text) =="
set +e
"$bin" examples/invalid.m3u8
status=$?
set -e
echo "exit code: $status"

echo
echo "== invalid playlist (JSON) =="
"$bin" --json examples/invalid.m3u8 || true
