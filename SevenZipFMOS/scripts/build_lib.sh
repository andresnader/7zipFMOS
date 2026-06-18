#!/usr/bin/env bash
# Called by Xcode before compiling the app target.
# Builds lib7zip_static.a if it doesn't exist or sources are newer.
set -e
REPO_ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
make -C "$REPO_ROOT/lib7zip" -f GNUmakefile -j$(sysctl -n hw.logicalcpu)
