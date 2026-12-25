#!/usr/bin/env bash
# Runs inside the Ubuntu 24.04 build container (see Dockerfile.linux-build).
# The source is mounted read-only at /src; work on a disposable copy in /tmp
# so generated translation files never touch the checkout.
set -euxo pipefail

rm -rf /tmp/src
cp -a /src /tmp/src

cmake -S /tmp/src -B /build -G Ninja -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_PREFIX_PATH=/opt/Qt/6.12.1/gcc_64 \
  -DBEEBEEP_BUILD_CALL_PLUGIN=OFF \
  -DBEEBEEP_BUILD_SCREENSHARE_PLUGIN=OFF

cmake --build /build --target beebeep -j "$(nproc)"
rm -rf /out/* || true
cmake --install /build --prefix /out --component app
