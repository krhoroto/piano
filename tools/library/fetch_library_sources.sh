#!/usr/bin/env bash
# Fetch listening-library sources (build time only).
#  primary engraving sources: Mutopia Project (public domain / CC BY-SA), ASAP dataset MusicXML (CC BY-NC-SA 4.0)
#  verification references (not bundled): CCARH/Humdrum WTC kern, NIFC Chopin first-edition Humdrum
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p sources refs
[ -d /tmp/mutopia ] || git clone -q --depth 1 --filter=blob:none --sparse https://github.com/MutopiaProject/MutopiaProject /tmp/mutopia
git -C /tmp/mutopia sparse-checkout set ftp/ChopinFF/O9 ftp/ChopinFF/O27 ftp/ChopinFF/O72 ftp/ChopinFF/O23 ftp/ChopinFF/O52 \
  ftp/RachmaninoffS/O23/rach-prelude23-05 ftp/BeethovenLv/O13/pathetique-1 ftp/BeethovenLv/O13/pathetique-2 ftp/BeethovenLv/O13/pathetique-3 \
  ftp/BeethovenLv/WoO59 ftp/BrahmsJ/O118/intermezzo ftp/ChopinFF/O10/op-10-12-wfi ftp/ChopinFF/O28/Chop-28-15 ftp/ChopinFF/O28/Chop-28-4 \
  ftp/ChopinFF/O64/chopin_valse_op64_no1 ftp/ChopinFF/O66 ftp/ChopinFF/O69/w10-h-moll-cfi ftp/DebussyC/L66 ftp/DebussyC/L75 \
  ftp/JoplinS/entertainer ftp/JoplinS/maple ftp/LisztF/S.172/liszt-consolation-no3 ftp/MozartWA/KV331 ftp/MozartWA/KV545 \
  ftp/RachmaninoffS/O3 ftp/SatieE/Gnossienne ftp/SatieE/gymnopedie_1 ftp/SchubertF/D899 ftp/SchumannR/O15 \
  $(for b in 846 847 848 849 850 851 853 855 856 857 860 861 862 865 869; do echo ftp/BachJS/BWV$b; done)
mkdir -p sources/mutopia && cp -r /tmp/mutopia/ftp/. sources/mutopia/
mkdir -p refs/mozart && for f in sonata11-3 sonata15-1; do [ -f refs/mozart/$f.krn ] || curl -sfL -o refs/mozart/$f.krn https://raw.githubusercontent.com/craigsapp/mozart-piano-sonatas/master/kern/$f.krn; done
mkdir -p refs/joplin && for f in entertainer mapleleaf; do [ -f refs/joplin/$f.krn ] || curl -sfL -o refs/joplin/$f.krn https://raw.githubusercontent.com/craigsapp/joplin/master/kern/$f.krn; done
mkdir -p refs/beethoven && for i in 1 2 3; do [ -f refs/beethoven/sonata08-$i.krn ] || curl -sfL -o refs/beethoven/sonata08-$i.krn https://raw.githubusercontent.com/craigsapp/beethoven-piano-sonatas/master/kern/sonata08-$i.krn; done
[ -d refs/nifc ] || git clone -q --depth 1 https://github.com/craigsapp/chopin-humdrum-nifc refs/nifc
[ -d refs/bach-wtc ] || git clone -q --depth 1 https://github.com/humdrum-tools/bach-wtc refs/bach-wtc
if [ ! -d refs/asap ]; then
  git clone -q --depth 1 --filter=blob:none --sparse https://github.com/fosfrancesco/asap-dataset refs/asap
  git -C refs/asap sparse-checkout set --no-cone '/Liszt/Gran_Etudes_de_Paganini/2_La_campanella/*' '/Chopin/Ballades/*' '/Chopin/Etudes_op_10/12/*' '/Schubert/Impromptu_op.90_D.899/3/*' '/Bach/Prelude/*/xml_score.musicxml' '/Bach/Fugue/*/xml_score.musicxml' '/metadata.csv'
fi
# La Campanella: engrave from the ASAP MusicXML (no Mutopia edition); beams are recomputed by LilyPond
mkdir -p sources/asap/campanella
musicxml2ly --no-beaming -o sources/asap/campanella/campanella.ly \
  refs/asap/Liszt/Gran_Etudes_de_Paganini/2_La_campanella/xml_score.musicxml
# Our own transcriptions (committed): Debussy Rêverie, hand-transcribed from the Fromont 1905 (PD) and
# Zheng 2024 (CC BY-SA 4.0) editions on IMSLP
mkdir -p sources/own && cp -r transcriptions/. sources/own/
# ... and their verification references: Audiveris OMR of both editions (branch omr-output, .github/workflows/omr.yml)
mkdir -p refs/omr && for f in reverie_fromont reverie_zxh; do [ -f refs/omr/$f.mxl ] || curl -sfL -o refs/omr/$f.mxl https://raw.githubusercontent.com/krhoroto/piano/omr-output/$f.mxl; done
pip install -q mido   # verify_performances.py
