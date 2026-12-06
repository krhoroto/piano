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
# Second independent reference: DCML Annotated Beethoven Sonatas note tables (CC BY-NC-SA 4.0, build-time only)
mkdir -p sources/dcml
git clone --depth 1 --filter=blob:none --sparse https://github.com/DCMLab/beethoven_piano_sonatas /tmp/dcml
git -C /tmp/dcml sparse-checkout set --no-cone '/notes/14-*'
cp /tmp/dcml/notes/14-?.notes.tsv sources/dcml/
