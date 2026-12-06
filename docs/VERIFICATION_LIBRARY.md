# Listening library — verification report

Generated from tools/library/out/verification (build time). Each piece is engraved from its source (Mutopia Project LilyPond,
or the ASAP MusicXML for La Campanella) and compared with independent encodings, bar by bar (aligned by dynamic programming).

* **notes confirmed** — share of our notes whose pitch appears in the aligned reference bar (±1 bar)
* **reference coverage** — share of the reference's notes found in ours (catches missing passages)
* **corrections** — notes changed because every reference that spoke agreed on a different pitch at the same onset (≤ 2 semitones)
* remaining differences are listed per bar in out/verification/<id>.json; many are editorial variants between editions

| piece | checked against | notes confirmed | ref. coverage | corrections |
|---|---|---|---|---|
| 녹턴 1번 내림나단조 Op.9-1 | NIFC 009-1-KI-001, NIFC 009-1b-Sm-001 | 99.7% | 99.2% | 2 |
| 녹턴 2번 내림마장조 Op.9-2 | NIFC 009-1-KI-002, NIFC 009-1b-Sm-002 | 97.8% | 96.9% | 6 |
| 녹턴 3번 나장조 Op.9-3 | NIFC 009-1-KI-003, NIFC 009-1b-Sm-003 | 95.1% | 94.1% | 21 |
| 녹턴 8번 내림라장조 Op.27-2 | NIFC 027-1-BH-002, NIFC 027-1-Sm-002, NIFC 027-1e-W-002 | 98.0% | 99.4% | 8 |
| 녹턴 19번 마단조 Op.72-1 (유작) | — (no second open encoding) | single source | — | 0 |
| 발라드 1번 사단조 Op.23 | NIFC 023-1-BH, NIFC 023-1a-Sm | 98.7% | 99.4% | 10 |
| 발라드 4번 바단조 Op.52 | NIFC 052-1-BH, NIFC 052-1-Sm | 98.9% | 98.7% | 14 |
| 전주곡 사단조 Op.23-5 | — (no second open encoding) | single source | — | 0 |
| 평균율 1권 1번 다장조 전주곡 BWV 846 | CCARH Humdrum, ASAP MusicXML | 100.0% | 100.0% | 0 |
| 평균율 1권 1번 다장조 푸가 BWV 846 | CCARH Humdrum, ASAP MusicXML | 100.0% | 99.5% | 0 |
| 평균율 1권 2번 다단조 전주곡 BWV 847 | CCARH Humdrum | 100.0% | 100.0% | 4 |
| 평균율 1권 2번 다단조 푸가 BWV 847 | CCARH Humdrum | 100.0% | 100.0% | 0 |
| 평균율 1권 3번 올림다장조 전주곡 BWV 848 | CCARH Humdrum, ASAP MusicXML | 100.0% | 100.0% | 0 |
| 평균율 1권 3번 올림다장조 푸가 BWV 848 | CCARH Humdrum, ASAP MusicXML | 100.0% | 99.8% | 0 |
| 평균율 1권 4번 올림다단조 전주곡 BWV 849 | CCARH Humdrum | 99.9% | 99.4% | 0 |
| 평균율 1권 4번 올림다단조 푸가 BWV 849 | CCARH Humdrum | 99.9% | 99.7% | 0 |
| 평균율 1권 5번 라장조 전주곡 BWV 850 | CCARH Humdrum | 99.9% | 100.0% | 0 |
| 평균율 1권 5번 라장조 푸가 BWV 850 | CCARH Humdrum | 99.9% | 100.0% | 0 |
| 평균율 1권 6번 라단조 전주곡 BWV 851 | CCARH Humdrum | 100.0% | 99.9% | 0 |
| 평균율 1권 6번 라단조 푸가 BWV 851 | CCARH Humdrum | 100.0% | 99.9% | 1 |
| 평균율 1권 8번 내림마단조 전주곡 BWV 853 | CCARH Humdrum | 99.9% | 100.0% | 0 |
| 평균율 1권 8번 내림마단조 푸가 BWV 853 | CCARH Humdrum | 99.9% | 100.0% | 2 |
| 평균율 1권 10번 마단조 전주곡 BWV 855 | CCARH Humdrum | 99.9% | 99.9% | 0 |
| 평균율 1권 10번 마단조 푸가 BWV 855 | CCARH Humdrum | 99.9% | 100.0% | 0 |
| 평균율 1권 11번 바장조 전주곡 BWV 856 | CCARH Humdrum, ASAP MusicXML | 100.0% | 100.0% | 0 |
| 평균율 1권 11번 바장조 푸가 BWV 856 | CCARH Humdrum, ASAP MusicXML | 99.9% | 99.9% | 2 |
| 평균율 1권 12번 바단조 전주곡 BWV 857 | CCARH Humdrum, ASAP MusicXML | 100.0% | 99.3% | 0 |
| 평균율 1권 12번 바단조 푸가 BWV 857 | CCARH Humdrum, ASAP MusicXML | 100.0% | 99.9% | 1 |
| 평균율 1권 15번 사장조 전주곡 BWV 860 | CCARH Humdrum, ASAP MusicXML | 99.8% | 99.7% | 4 |
| 평균율 1권 15번 사장조 푸가 BWV 860 | CCARH Humdrum, ASAP MusicXML | 99.9% | 99.8% | 0 |
| 평균율 1권 16번 사단조 전주곡 BWV 861 | CCARH Humdrum | 100.0% | 99.8% | 0 |
| 평균율 1권 16번 사단조 푸가 BWV 861 | CCARH Humdrum | 100.0% | 99.7% | 2 |
| 평균율 1권 17번 내림가장조 전주곡 BWV 862 | CCARH Humdrum, ASAP MusicXML | 99.9% | 100.0% | 0 |
| 평균율 1권 17번 내림가장조 푸가 BWV 862 | CCARH Humdrum, ASAP MusicXML | 100.0% | 100.0% | 0 |
| 평균율 1권 20번 가단조 전주곡 BWV 865 | CCARH Humdrum, ASAP MusicXML | 100.0% | 100.0% | 0 |
| 평균율 1권 20번 가단조 푸가 BWV 865 | CCARH Humdrum, ASAP MusicXML | 100.0% | 100.0% | 0 |
| 평균율 1권 24번 나단조 전주곡 BWV 869 | CCARH Humdrum | 100.0% | 100.0% | 0 |
| 평균율 1권 24번 나단조 푸가 BWV 869 | CCARH Humdrum | 99.8% | 99.8% | 2 |
| 라 캄파넬라 (파가니니 대연습곡 3번) | ASAP 실제 연주 29개 | 99.2% | — | 0 |

Not included: Ballades No.2 and No.3 (the only open encodings, ASAP, lack slurs and pedalling — not edition-like);
Rachmaninoff Piano Concerto No.2 (needs the orchestra, no open verified encoding); Paganini Rhapsody Op.43 (still under copyright in the US).
