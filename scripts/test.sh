#!/usr/bin/env sh
set -e
root="$(cd "$(dirname "$0")/.." && pwd)"
"${LUA:-lua}" "$root/tests/run.lua"
