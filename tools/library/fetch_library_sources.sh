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
  ftp/BachJS/BWV772 ftp/BachJS/BWV775 ftp/BachJS/BWV779 ftp/BachJS/BWV784 ftp/BachJS/BWV988/bwv-988-aria \
  ftp/MozartWA/KV397 ftp/BeethovenLv/O49/LVB_Sonate_49no2_1 ftp/BeethovenLv/O49/LVB_Sonate_49no2_2 ftp/BeethovenLv/O31/LVB_Sonate_31no2_1 \
  ftp/BeethovenLv/O57/LVB_Sonate_57_3 ftp/ChopinFF/O28/Chop-28-7 ftp/ChopinFF/O28/Chop-28-20 ftp/ChopinFF/O25/chopin-op-25-01 ftp/ChopinFF/O10/chp-10-05 \
  ftp/SchubertF/D780/MomentsNo3 ftp/SchumannR/O68/schumann-op68-10-gai-laboureur ftp/Mendelssohn-BartholdyF/O19/Lieder-ohne-Worte-Venetianisches-Gondellied-Op19-No6 \
  ftp/TchaikovskyPI/O39/16OldFrenchSong ftp/GriegE/O65/troldhaugen ftp/SatieE/Gnossienne ftp/BurgmullerJFF/O100/25EF-02 \
  ftp/JoplinS/solace \
  $(for b in 846 847 848 849 850 851 853 855 856 857 860 861 862 865 869; do echo ftp/BachJS/BWV$b; done)
mkdir -p sources/mutopia && cp -r /tmp/mutopia/ftp/. sources/mutopia/
mkdir -p refs/mozart && for f in sonata11-3 sonata15-1 sonata15-2 sonata15-3; do [ -f refs/mozart/$f.krn ] || curl -sfL -o refs/mozart/$f.krn https://raw.githubusercontent.com/craigsapp/mozart-piano-sonatas/master/kern/$f.krn; done
mkdir -p refs/joplin && for f in entertainer mapleleaf solace; do [ -f refs/joplin/$f.krn ] || curl -sfL -o refs/joplin/$f.krn https://raw.githubusercontent.com/craigsapp/joplin/master/kern/$f.krn; done
mkdir -p refs/beethoven && for f in sonata08-1 sonata08-2 sonata08-3 sonata17-1 sonata20-1 sonata20-2 sonata23-3; do [ -f refs/beethoven/$f.krn ] || curl -sfL -o refs/beethoven/$f.krn https://raw.githubusercontent.com/craigsapp/beethoven-piano-sonatas/master/kern/$f.krn; done
[ -d refs/nifc ] || git clone -q --depth 1 https://github.com/craigsapp/chopin-humdrum-nifc refs/nifc
[ -d refs/bach-wtc ] || git clone -q --depth 1 https://github.com/humdrum-tools/bach-wtc refs/bach-wtc
mkdir -p refs/chopin-fe && for f in 072-1-MEIf-001-nocturne; do [ -f refs/chopin-fe/$f.krn ] || curl -sfL -o refs/chopin-fe/$f.krn https://raw.githubusercontent.com/pl-wnifc/humdrum-chopin-first-editions/main/kern/$f.krn; done
# DCML annotated corpora (notes TSV, CC BY-SA 4.0) as extra verification references
mkdir -p refs/dcml/debussy_suite_bergamasque && [ -f refs/dcml/debussy_suite_bergamasque/l075-03_suite_clair.notes.tsv ] || curl -sfL -o refs/dcml/debussy_suite_bergamasque/l075-03_suite_clair.notes.tsv https://raw.githubusercontent.com/DCMLab/debussy_suite_bergamasque/main/notes/l075-03_suite_clair.notes.tsv
mkdir -p refs/dcml/debussy_deux_arabesques && [ -f refs/dcml/debussy_deux_arabesques/l066-01_arabesques_premiere.tsv ] || curl -sfL -o refs/dcml/debussy_deux_arabesques/l066-01_arabesques_premiere.tsv https://raw.githubusercontent.com/DCMLab/debussy_deux_arabesques/main/notes/l066-01_arabesques_premiere.tsv
mkdir -p refs/dcml/debussy_deux_arabesques && [ -f refs/dcml/debussy_deux_arabesques/l066-02_arabesques_deuxieme.tsv ] || curl -sfL -o refs/dcml/debussy_deux_arabesques/l066-02_arabesques_deuxieme.tsv https://raw.githubusercontent.com/DCMLab/debussy_deux_arabesques/main/notes/l066-02_arabesques_deuxieme.tsv
mkdir -p refs/dcml/debussy_other_piano_pieces && [ -f refs/dcml/debussy_other_piano_pieces/l068_reverie.tsv ] || curl -sfL -o refs/dcml/debussy_other_piano_pieces/l068_reverie.tsv https://raw.githubusercontent.com/DCMLab/debussy_other_piano_pieces/main/notes/l068_reverie.tsv
mkdir -p refs/dcml/grieg_lyric_pieces && [ -f refs/dcml/grieg_lyric_pieces/op65n06.notes.tsv ] || curl -sfL -o refs/dcml/grieg_lyric_pieces/op65n06.notes.tsv https://raw.githubusercontent.com/DCMLab/grieg_lyric_pieces/main/notes/op65n06.notes.tsv
mkdir -p refs/dcml/schumann_kinderszenen && [ -f refs/dcml/schumann_kinderszenen/n07.notes.tsv ] || curl -sfL -o refs/dcml/schumann_kinderszenen/n07.notes.tsv https://raw.githubusercontent.com/DCMLab/schumann_kinderszenen/main/notes/n07.notes.tsv
mkdir -p refs/dcml/schumann_kinderszenen && [ -f refs/dcml/schumann_kinderszenen/n01.notes.tsv ] || curl -sfL -o refs/dcml/schumann_kinderszenen/n01.notes.tsv https://raw.githubusercontent.com/DCMLab/schumann_kinderszenen/main/notes/n01.notes.tsv
mkdir -p refs/dcml/beethoven_piano_sonatas && [ -f refs/dcml/beethoven_piano_sonatas/08-1.notes.tsv ] || curl -sfL -o refs/dcml/beethoven_piano_sonatas/08-1.notes.tsv https://raw.githubusercontent.com/DCMLab/beethoven_piano_sonatas/main/notes/08-1.notes.tsv
mkdir -p refs/dcml/beethoven_piano_sonatas && [ -f refs/dcml/beethoven_piano_sonatas/08-2.notes.tsv ] || curl -sfL -o refs/dcml/beethoven_piano_sonatas/08-2.notes.tsv https://raw.githubusercontent.com/DCMLab/beethoven_piano_sonatas/main/notes/08-2.notes.tsv
mkdir -p refs/dcml/beethoven_piano_sonatas && [ -f refs/dcml/beethoven_piano_sonatas/08-3.notes.tsv ] || curl -sfL -o refs/dcml/beethoven_piano_sonatas/08-3.notes.tsv https://raw.githubusercontent.com/DCMLab/beethoven_piano_sonatas/main/notes/08-3.notes.tsv
mkdir -p refs/dcml/beethoven_piano_sonatas && [ -f refs/dcml/beethoven_piano_sonatas/17-1.notes.tsv ] || curl -sfL -o refs/dcml/beethoven_piano_sonatas/17-1.notes.tsv https://raw.githubusercontent.com/DCMLab/beethoven_piano_sonatas/main/notes/17-1.notes.tsv
mkdir -p refs/dcml/beethoven_piano_sonatas && [ -f refs/dcml/beethoven_piano_sonatas/20-1.notes.tsv ] || curl -sfL -o refs/dcml/beethoven_piano_sonatas/20-1.notes.tsv https://raw.githubusercontent.com/DCMLab/beethoven_piano_sonatas/main/notes/20-1.notes.tsv
mkdir -p refs/dcml/beethoven_piano_sonatas && [ -f refs/dcml/beethoven_piano_sonatas/20-2.notes.tsv ] || curl -sfL -o refs/dcml/beethoven_piano_sonatas/20-2.notes.tsv https://raw.githubusercontent.com/DCMLab/beethoven_piano_sonatas/main/notes/20-2.notes.tsv
mkdir -p refs/dcml/beethoven_piano_sonatas && [ -f refs/dcml/beethoven_piano_sonatas/23-3.notes.tsv ] || curl -sfL -o refs/dcml/beethoven_piano_sonatas/23-3.notes.tsv https://raw.githubusercontent.com/DCMLab/beethoven_piano_sonatas/main/notes/23-3.notes.tsv
mkdir -p refs/dcml/mozart_piano_sonatas && [ -f refs/dcml/mozart_piano_sonatas/K331-3.notes.tsv ] || curl -sfL -o refs/dcml/mozart_piano_sonatas/K331-3.notes.tsv https://raw.githubusercontent.com/DCMLab/mozart_piano_sonatas/main/notes/K331-3.notes.tsv
mkdir -p refs/dcml/mozart_piano_sonatas && [ -f refs/dcml/mozart_piano_sonatas/K545-1.notes.tsv ] || curl -sfL -o refs/dcml/mozart_piano_sonatas/K545-1.notes.tsv https://raw.githubusercontent.com/DCMLab/mozart_piano_sonatas/main/notes/K545-1.notes.tsv
mkdir -p refs/dcml/mozart_piano_sonatas && [ -f refs/dcml/mozart_piano_sonatas/K545-2.notes.tsv ] || curl -sfL -o refs/dcml/mozart_piano_sonatas/K545-2.notes.tsv https://raw.githubusercontent.com/DCMLab/mozart_piano_sonatas/main/notes/K545-2.notes.tsv
mkdir -p refs/dcml/mozart_piano_sonatas && [ -f refs/dcml/mozart_piano_sonatas/K545-3.notes.tsv ] || curl -sfL -o refs/dcml/mozart_piano_sonatas/K545-3.notes.tsv https://raw.githubusercontent.com/DCMLab/mozart_piano_sonatas/main/notes/K545-3.notes.tsv
[ -d refs/inventions ] || git clone -q --depth 1 https://github.com/humdrum-tools/inventions refs/inventions
if [ ! -d refs/asap ]; then
  git clone -q --depth 1 --filter=blob:none --sparse https://github.com/fosfrancesco/asap-dataset refs/asap
  git -C refs/asap sparse-checkout set --no-cone '/Liszt/Gran_Etudes_de_Paganini/2_La_campanella/*' '/Chopin/Ballades/*' '/Chopin/Etudes_op_10/12/*' '/Schubert/Impromptu_op.90_D.899/*' '/Schubert/Moment_musical_no_3/*' '/Chopin/Etudes_op_10/5/*' '/Chopin/Etudes_op_25/1/*' '/Beethoven/Piano_Sonatas/17-1/*' '/Beethoven/Piano_Sonatas/8-1/*' '/Brahms/Six_Pieces_op_118/2/*' '/Bach/Prelude/*/xml_score.musicxml' '/Bach/Fugue/*/xml_score.musicxml' '/metadata.csv'
fi
# La Campanella: engrave from the ASAP MusicXML (no Mutopia edition); beams are recomputed by LilyPond
mkdir -p sources/asap/campanella
musicxml2ly --no-beaming -o sources/asap/campanella/campanella.ly \
  refs/asap/Liszt/Gran_Etudes_de_Paganini/2_La_campanella/xml_score.musicxml
# Our own transcriptions (committed): Massenet Thaïs Méditation (Heugel piano solo, PD), Debussy Rêverie, hand-transcribed from the Fromont 1905 (PD) and
# Zheng 2024 (CC BY-SA 4.0) editions on IMSLP
mkdir -p sources/own && cp -r transcriptions/. sources/own/
# ... and their verification references: Audiveris OMR of both editions (branch omr-output, .github/workflows/omr.yml)
mkdir -p refs/omr && cp transcriptions/massenet_thais_meditation/omr_heugel.mxl refs/omr/thais_heugel.mxl
cp transcriptions/debussy_reverie/omr_fromont.mxl refs/omr/reverie_fromont.mxl
cp transcriptions/debussy_reverie/omr_zxh.mxl refs/omr/reverie_zxh.mxl
pip install -q mido   # verify_performances.py
# PDMX (public-domain MuseScore scores, zenodo 15571083) subset, fetched by .github/workflows/pdmx.yml to branch pdmx-output
python3 - <<'P'
import json, os, subprocess
for pid, refs in json.load(open("refs.json")).items():
    for r in refs:
        if "pdmx" in r and not os.path.exists(os.path.join("refs", r["path"])):
            os.makedirs(os.path.dirname(os.path.join("refs", r["path"])), exist_ok=True)
            subprocess.run(["curl", "-sfL", "-o", os.path.join("refs", r["path"]),
                            "https://raw.githubusercontent.com/krhoroto/piano/pdmx-output/" + r["pdmx"]], check=False)
P
