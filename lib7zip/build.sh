#!/usr/bin/env bash
set -e
cd "$(dirname "$0")"
make -f GNUmakefile -j$(sysctl -n hw.logicalcpu)
echo "lib7zip_static.a ready at lib7zip/b/m_arm64/lib7zip_static.a"
