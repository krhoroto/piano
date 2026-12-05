#!/usr/bin/env bash
# Fetch primary (Mutopia, CC BY-SA 2.5) and reference (kernScores, build-time only) sources.
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p sources/mutopia sources/kern
git clone --depth 1 --filter=blob:none --sparse https://github.com/MutopiaProject/MutopiaProject /tmp/mutopia
git -C /tmp/mutopia sparse-checkout set ftp/BeethovenLv/O27/moonlight
cp /tmp/mutopia/ftp/BeethovenLv/O27/moonlight/moonlight-lys/moonlight?-a4.ly sources/mutopia/
git clone --depth 1 --filter=blob:none --sparse https://github.com/craigsapp/beethoven-piano-sonatas /tmp/bps
git -C /tmp/bps sparse-checkout set kern
cp /tmp/bps/kern/sonata14-?.krn sources/kern/
sha256sum sources/mutopia/* sources/kern/*
