#!/usr/bin/env bash
# Fetch listening-library sources (build time only).
#  primary engraving sources: Mutopia Project (public domain / CC BY-SA), ASAP dataset MusicXML (CC BY-NC-SA 4.0)
#  verification references (not bundled): CCARH/Humdrum WTC kern, NIFC Chopin first-edition Humdrum
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p sources refs
[ -d /tmp/mutopia ] || git clone -q --depth 1 --filter=blob:none --sparse https://github.com/MutopiaProject/MutopiaProject /tmp/mutopia
git -C /tmp/mutopia sparse-checkout set ftp/ChopinFF/O9 ftp/ChopinFF/O27 ftp/ChopinFF/O72 ftp/ChopinFF/O23 ftp/ChopinFF/O52 \
  ftp/RachmaninoffS/O23/rach-prelude23-05 $(for b in 846 847 848 849 850 851 853 855 856 857 860 861 862 865 869; do echo ftp/BachJS/BWV$b; done)
mkdir -p sources/mutopia && cp -r /tmp/mutopia/ftp/. sources/mutopia/
[ -d refs/nifc ] || git clone -q --depth 1 https://github.com/craigsapp/chopin-humdrum-nifc refs/nifc
[ -d refs/bach-wtc ] || git clone -q --depth 1 https://github.com/humdrum-tools/bach-wtc refs/bach-wtc
if [ ! -d refs/asap ]; then
  git clone -q --depth 1 --filter=blob:none --sparse https://github.com/fosfrancesco/asap-dataset refs/asap
  git -C refs/asap sparse-checkout set --no-cone '/Liszt/Gran_Etudes_de_Paganini/2_La_campanella/*' '/Chopin/Ballades/*' '/Bach/Prelude/*/xml_score.musicxml' '/Bach/Fugue/*/xml_score.musicxml' '/metadata.csv'
fi
# La Campanella: engrave from the ASAP MusicXML (no Mutopia edition); beams are recomputed by LilyPond
mkdir -p sources/asap/campanella
musicxml2ly --no-beaming -o sources/asap/campanella/campanella.ly \
  refs/asap/Liszt/Gran_Etudes_de_Paganini/2_La_campanella/xml_score.musicxml
pip install -q mido   # verify_performances.py
