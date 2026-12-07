\version "2.24.0"
%% Sergei Rachmaninoff, Piano Concerto No.2 in C minor Op.18, II. Adagio sostenuto — piano solo part only
%% Transcribed for Moonlight by hand from the page images of the Gutheil two-piano edition
%% (Moscow: A. Gutheil, n.d. [1901]; Piano I = solo part), IMSLP #105589, public domain.
%% Every bar was read from the page images (Audiveris OMR runs were used only as a cross-check).
%% Bars 1-4 (orchestra alone) are omitted; bar numbers follow the edition. The orchestral melody is not
%% included, so in places the piano accompaniment stands alone.
%% The edition prints no metronome marks. The hidden counts (56, 63, 72, 84) are playback estimates from common
%% performance tempos so that 'a tempo' returns to the section's tempo; only the words are printed.
%% This transcription is dedicated to the public domain (CC0 1.0).
\header {
  title = "Piano Concerto No.2, II (solo part)" composer = "Sergei Rachmaninoff"
  source = "A. Gutheil, Moscow [1901], two-piano reduction, Piano I (IMSLP #105589)"
  license = "Public Domain"
  maintainer = "Moonlight (hand transcription from the edition's page images)"
}
rhAll = {
  % ---- edition p.25 ----
  % 1-4 orchestra only
  
  % 5
  << { \tuplet 3/2 4 { gis8\p( b e' gis' dis' e' gis' b' d' eis' gis' b' } |
       \tuplet 3/2 4 { cis' eis' gis' b' cis' eis' gis' a' c' dis' fis' a' } |
       \tuplet 3/2 4 { b dis' fis' a' b dis' fis' gis' b d' eis' gis' } |
       \tuplet 3/2 4 { ais cis' e' gis' a c' e' fis' a b dis' fis') } }
  \\ { gis1 | a1 | gis1 | fis2 <fis a>4-- \tuplet 3/2 { fis4 fis8 } } >> |
  % 9 (17)
  << { \tuplet 3/2 4 { gis8( b e' gis' dis' e' gis' b' d' eis' gis' b' } |
       \tuplet 3/2 4 { cis' eis' gis' b' cis' eis' fis' a' c' dis' fis' a' } |
       \tuplet 3/2 4 { b dis' fis' a' b dis' e' gis' b d' eis' gis' } |
       \tuplet 3/2 4 { ais^\markup{\italic rit.} cis' e' gis' ais cis' e' fis' a dis' b fis') } }
  \\ { gis1 | a1 | gis1 | gis2 fis2-- } >> |
  % 13
  \time 3/2
  << { \tuplet 3/2 4 { gis8(^\markup{\bold "a tempo"} b e' gis' b e' gis\< b e' b'\> b e' cis'\< dis' a' b'\> b b'\!) } }
  \\ { gis1 a2 } >> |
  \time 4/4
  << { \tuplet 3/2 4 { gis8( b e' gis' b\< e' bis dis'\> fis' bis' dis' gis'\!) } }
  \\ { gis2 gis2 } >> |
  << { \tuplet 3/2 4 { b8( e' gis' b' e' gis') } r8 d''8(\mf e'' d'') }
  \\ { g2 s2 } >> |
  % ---- edition p.26 ----
  % 16 (3/2)
  \time 3/2
  cis''8(-- d''--) e''4-- 
  << { \tuplet 3/2 4 { cis'8(\< e' a' a' e' a') d'(\> f' gis' d'' e' gis'\!) } } \\ { cis'2 d'2 } >> |
  % 17
  \time 4/4
  << { \tuplet 3/2 4 { cis'8(\< e' a' cis'' e' a') b(\> cis' g' cis'' cis' g'\!) } } \\ { cis'2 b2 } >> |
  % 18
  << { \tuplet 3/2 { gis8( cis' e' } gis'8\mf bis' cis''8 b' c'' ais') } \\ { gis2 s2 } >> |
  % 19 (3/2) = bar 13 with the top b' rolled in; NOTE beats 3-4 end "dis' e'" here (p24 bar 13 has "b e'": recheck)
  \time 3/2
  << { \tuplet 3/2 4 { gis8(\p b e' gis' b e' gis b e' b' dis' e' cis'\< dis' a' b'\> b b'\!) } }
  \\ { gis2 s2 a2 } \\ { b'8 s8 s4 s1 } >> |
  % 20 (3/2)
  << { \tuplet 3/2 4 { b8( e' gis' b' e' gis') b( fis' gis' b' b fis') gis( b fis' cis'' b eis') } }
  \\ { gis2 gis2 gis2 } >> |
  % 21
  \time 4/4
  << { \tuplet 3/2 4 { a8( cis' fis' cis'' cis' fis') c'( e' fis' c'' dis' fis') } } \\ { a2 c'2 } >> |
  % 22
  << { \tuplet 3/2 4 { b8(\< e' gis' b' e' gis') b(\> cis' eis' b' cis' eis'\!) } } \\ { b2 b2 } >> |
  % 23
  << { \tuplet 3/2 4 { ais8( e' ais' a e' a' a^\markup{\italic rit.} dis' a' b' dis' a) } } \\ { ais4 a4 a2 } >> |
  % 24 [18] a tempo: the solo takes the theme
  gis8^\markup{\bold "a tempo"} r8 b'4\(\mf^\markup{\italic espressivo} e'' eis'' |
  % 25
  eis''2 fis''4 a'' |
  % 26
  dis''2 e''4 gis'' |
  % 27
  cis''2 e''4 fis'' |
  % 28 (3/2)
  \time 3/2
  gis''4 gis''~ gis''8 gis''(\< fis'' gis'') gis''(\> a'' fis'' e''\!) |
  % 29
  \time 4/4
  gis''2 gis''8 fis''-- gis''-- fis''-- |
  % 30
  gis''2-- gis''8\) r8 r4 |
  % ---- edition p.27 ----
  % 31 (3/2)
  \time 3/2
  r4 e''4~\(\mf e''8 e''\< d'' e'' e''\> f'' dis'' cis''\! |
  % 32
  \time 4/4
  e''2~ e''8 dis''--\> e''-- dis''--\! |
  % 33
  e''2--~ e''8\) r8\> r4\! |
  % 34 (3/2)
  \time 3/2
  r4 gis''4~\( gis''8 gis''\< fis'' gis'' gis''\> a'' fis'' e''\! |
  % 35 (3/2)
  gis''2~ gis''8 gis''\< fis'' gis'' gis''\f a'' fis'' eis'' |
  % 36
  \time 4/4
  fis''2~ fis''8 gis''\> e'' dis''\! |
  % 37
  e''4 b''4--\f ais''8--( gis''-- gis''-- ais''--) |
  % 38
  fis''4(_\markup{\italic dim.} gis''4) e''4.--(^\markup{\italic ten.} dis''8)\) |
  % 39 [19] pp
  \clef bass
  \tuplet 3/2 4 { s8 b(\pp dis' fis' ais b dis' fis' a bis dis' fis') } |
  % 40
  \tuplet 3/2 4 { gis8( bis dis' fis' gis b cis' e' g ais cis' e') } |
  % 41
  \tuplet 3/2 4 { fis8( ais cis' e' fis ais b dis' eis gis b dis') } |
  % 42
  \tuplet 3/2 4 { eis8( gis b cis' e gis b cis' e g ais cis') } |
  % 43
  \tuplet 3/2 4 { dis8(\pp\< fis b dis' e b cis' e'\! e\> ais cis' fis'\!) } |
  % 44
  \tuplet 3/2 4 { dis8(\< fis b dis' e b cis' e'\! e\> ais cis' fis'\!) } |
  % ---- edition p.28 ----
  % 45
  \tuplet 3/2 4 { dis8( b dis' fis' fis b dis' fis' fis b dis' fis') } |
  % 46
  R1\> | \clef treble
  % 47 Un poco piu animato
  \tempo "Un poco più animato." 4 = 63
  << { r8 b''( a'' b'') b''( cis''' b'' gis'') } \\ { r2 r4 d''4~ } >> |
  % 48
  << { a''8( b'' gis'' fis'') gis''( a'' fis'' eis'') } \\ { d''2. b'4 } >> |
  % 49
  << { fis''2.( eis''4) } \\ { b'8(\< a' b' cis'' cis''\> d'' b' a'\!) } >> |
  % 50
  \tuplet 3/2 4 { <a' fis''>8(\p fis' gis' \grace { fis'16 gis' } fis'8 eis' fis' a' fis' a' b' fis' b') } |
  % 51
  << { <fis' cis''>8 fis''( e'' fis'') fis''( gis'' e'' dis'') } \\ { r4 <a' c''>2.\mf } >> |
  % 52
  << { e''8( fis'' dis'' cis'') dis''( e'' \grace { cis''32 dis'' } cis''8 bis') } \\ { <a' cis''>4 <fis' a'>2 fis'4 } >> |
  % 53
  << { cis''2.( bis'4) } \\ { fis'8(\< e' fis' gis' gis'\> a' fis' e'\!) } >> |
  % 54
  \tuplet 3/2 4 { <e' cis''>8( cis' dis' \grace { cis'16 dis' } cis'8 bis cis' e' cis' gis' cis' cis'' cis') } |
  % 55 [20]
  << { \tuplet 3/2 4 { g8(\pp a cis' e' dis' e') d'( e' g' bes' d' e') } } \\ { g2 d'2 } >> |
  % 56
  << { \tuplet 3/2 4 { cis'8( e' g' a' fis' g') gis'( b' d'' f'' gis a) } } \\ { cis'2 gis'2 } >> |
  % 57
  << { \tuplet 3/2 4 { g8( a cis' e' dis' e') d'( e' g' bes' d' e') } } \\ { g2 d'2 } >> |
  % 58
  << { \tuplet 3/2 4 { cis'8( e' g' a' e' f') g'(^\markup{\italic rit.} a' cis'' e'' g a) } } \\ { cis'2 g'2 } >> |
  % 59 a tempo
  << { \tuplet 3/2 4 { f8(^\markup{\bold "a tempo"} a cis' e' cis' d') e'( f' gis' a' e' f') } } \\ { f2 e'2 } >> |
  % 60
  << { \tuplet 3/2 4 { d'8( f' gis' bes' f' gis') a'( cis'' d'' f'' g a) } } \\ { d'2 a'2 } >> |
  % ---- edition p.29 ----
  % 61
  << { \tuplet 3/2 4 { f8( a cis' e' cis' d') e'( f' gis' a' e' f') } } \\ { f2 e'2 } >> |
  % 62
  << { \tuplet 3/2 4 { d'8( f' gis' bes' f' gis') a'(^\markup{\italic rit.} cis'' d'' f'' a' d'') } } \\ { d'2 a'2 } >> |
  % 63 a tempo
  << { r8^\markup{\bold "a tempo"} <a' a''>8( <g' g''> <a' a''> <bes' bes''> <c'' c'''> <a' a''> <g' g''> } \\ { <a' cis''>4. s8 d''2 } >> |
  % 64
  << { a''2) r8 <bes' bes''>8( <a' a''> <bes' bes''> } \\ { <a' cis''>2 r8 <bes' cis''>4. } >> |
  % 65
  << { <c'' c'''>8 <c'' c'''> <bes' bes''> <c'' c'''> <c'' c'''> <cis'' cis'''> <bes' bes''> <a' a''>) } \\ { f''2 e''2 } >> |
  % 66
  << { c'''2 r8 <d'' d'''>8( <b' b''> <d'' d'''>) } \\ { <c'' f''>2 r8 <d'' f''>4. } >> |
  % 67 allargando ff
  << { <e'' e'''>8--(\ff^\markup{\italic allargando} <cis'' cis'''>-- <e'' e'''>-- <fis'' fis'''>-- <fis'' fis'''>-- <g'' g'''>-- <e'' e'''>-- <cis'' cis'''>--) } \\ { cis'''2 b''2 } >> |
  % 68
  << { <fis'' fis'''>4-- <cis'' cis'''>8(_\markup{\italic dim.} <d'' d'''>) <e'' e'''>8( <f'' f'''> <d'' d'''> <b' b''>) } \\ { ais''2 a''2 } >> |
  % 69 a tempo
  <e'' gis'' e'''>8\arpeggio^\markup{\bold "a tempo"} r8 r4 r2 |
  % 70
  R1 |
  % 71 [21]
  << { r8 a''(\mf g'' a'') a''( b'' g'' fis'') } \\ { r2 r4 c''4~ } >> |
  % 72
  << { g''8( a'' fis'' e'') fis''( g'' e'' dis'') } \\ { c''2. a'4 } >> |
  % 73
  << { e''2.( dis''4) } \\ { a'8(\< g' a' b' b'\> c'' a' g'\!) } >> |
  % 74
  \tuplet 3/2 4 { <g' e''>8(\p e' fis' \grace { e'16 fis' } e'8 dis' e' g' e' g' a' e' a') } |
  % ---- edition p.30 ----
  % 75
  << { <e' b'>8 e''( d'' e'') e''( fis'' d'' cis'') } \\ { r4 <f' a'>2.\mf } >> |
  % 76
  << { d''8( e'' cis'' b') cis''( d'' \grace { b'32 cis'' } b'8 ais') } \\ { <g' b'>4 <e' g'>2 e'4 } >> |
  % 77
  << { b'2.( ais'4) } \\ { e'8(\< d' e' fis' fis'\> g' e' d'\!) } >> |
  % 78
  \tuplet 3/2 4 { <d' b'>8( b cis' \grace { b16 cis' } b8 ais b d' b fis' b b' b) } |
  % 79
  << { f16(\p fis g b d' cis' d' cis') c'( des' d' f' as' c' d' c') } \\ { f2 c'2 } >> |
  % 80
  << { b16( d' f' fis' g' d' es' f') fis'( as' a' c'' es'' f g f) } \\ { b2 fis'2 } >> |
  % 81
  << { f16( fis g b d' cis' d' cis') c'( des' d' f' as' c' d' c') } \\ { f2 c'2 } >> |
  % 82
  << { b16(^\markup{\italic rit.} d' f' fis' g' d' es' e' f' fis' g' b' d'' \clef bass f g f) } \\ { b2 f'2 } >> |
  % 83 a tempo
  << { es16(^\markup{\bold "a tempo"} g bes b d' b c' cis' \clef treble d' es' f' fis' g' d' es' d') } \\ { es2 d'2 } >> |
  % 84
  << { c'16( d' es' fis' as' es' f' fis' g' bes' b' c'' es'' \clef bass f g f) } \\ { c'2 g'2 } >> |
  % 85
  << { es16( g bes b d' b c' cis' \clef treble d' es' f' fis' g' d' es' d') } \\ { es2 d'2 } >> |
  % 86
  << { c'16( d' es' fis' as' es' f' fis' g'^\markup{\italic rit.} bes' b' c'') \tuplet 3/2 { es''8( g' c'') } } \\ { c'2 g'2 } >> |
  % 87 [22] a tempo
  << { r8^\markup{\bold "a tempo"} <g' g''>8( <f' f''> <g' g''> <as' as''> <bes' bes''> <g' g''> <f' f''>) } \\ { <g' b'>4.\f s8 c''2 } >> |
  % 88 (page 31)
  << { g''2 r8 <as' as''>8( <g' g''> <as' as''> } \\ { <g' b'>2 r8 <as' b'>4. } >> |
  % 89
  << { <bes' bes''>8_\markup{\italic cresc.} <bes' bes''> <as' as''> <bes' bes''> <bes' bes''> <b' b''> <as' as''> <g' g''>) } \\ { es''2 d''2 } >> |
  % 90
  << { bes''2 r8 <c'' c'''>8( <a' a''> <c'' c'''>) } \\ { <bes' es''>2 r8 <c'' es''>4. } >> |
  % 91 allargando ff
  << { <d'' d'''>8--(\ff^\markup{\italic allargando} <b' b''>-- <d'' d'''>-- <e'' e'''>-- <e'' e'''>-- <f'' f'''>-- <d'' d'''>-- <b' b''>--) } \\ { <g'' b''>2 a''2 } >> |
  % 92
  << { <e'' e'''>4-- <b' b''>8( <c'' c'''>) <d'' d'''>8(_\markup{\italic dim.} <es'' es'''> <c'' c'''> <a' a''>) } \\ { gis''2 g''2 } >> |
  % 93 Piu animato
  \tempo "Più animato." 4 = 72
  << { <c'' e'' g'' d'''>8\p r8 r4 <c' c''>2~ } \\ { s4 d'8\< e'\! e'4 fis'8 g' } >> |
  % 94
  << { c''2 e''2~ } \\ { gis'8( a' fis' gis' gis'4 a'8 b') } \\ { c'2 e'2~ } >> |
  % 95
  << { e''2 g''2~ } \\ { b'8( c'' a' b' b'4 c''8 d'') } \\ { e'2 g'2~ } >> |
  % 96
  << { g''2 gis''4 a''4 } \\ { d''8( e'' c'' d'' d'' e'' e'' fis'') } \\ { g'2 gis'4 a'4 } >> |
  % ---- edition p.31 ----
  % 97
  << { <a' b' fis'' b''>4-.\p <bis b'>4 <cis' cis''>2~ } \\ { r4 dis'8( e') e'4 fis'8( gis') } >> |
  % 98
  << { <cis' cis''>4 <dis' dis''>4\< <e' e''>2\! } \\ { gis'8( a') fis'( gis') gis'4 a'8( b') } >> |
  % 99
  << { <e' e''>4 <fis' fis''>4\< <gis' gis''>2\! } \\ { b'8( cis'') a'( b') b'4 cis''8( dis'') } >> |
  % 100
  << { <gis' gis''>4 <a' a''>2 <b' b''>4 } \\ { dis''8( e'') cis''(\< dis'' e'' fis''\!) dis''(\> e''\!) } >> |
  % 101
  << { \grace a''8( <cis'' a'' cis'''>1) } \\ { r4 cis'8( dis') e'4 fis'8( gis') } \\ { s2 <cis' cis''>2 } >> |
  % 102
  << { <d' d''>2 <fis' fis''>2 } \\ { gis'8( a' fis' gis') a'4 b'8( cis'') } >> |
  % 103
  << { <a' a''>2 <b' b''>2 } \\ { cis''8( d'' b' cis'') d''4 e''8( fis'') } >> |
  % 104
  << { <cis'' cis'''>2 <dis'' dis'''>2^\markup{\italic rit.} } \\ { fis''8( gis'' eis'' fis'') a''8--( b''--) <bis' bis''>8-- <cis'' cis'''>8-- } >> |
  % 105 [23]
  << { \grace { eis'32[( cis'' eis'' eis'' cis''' eis''' cis''']) } cis''''1-> } \\
     { s4 \tuplet 26/12 { s16*6
       gis'16 eis' gis' cis'' eis'' gis'' a''
       gis'' eis'' gis'' cis''' eis''' \ottava #1 gis''' a'''
       gis''' eis''' gis''' cis'''' dis'''' eis'''' } } >> |
  % 106
  \tuplet 10/4 { cis''''16->( gis''' eis''' \ottava #0 cis''' gis'' eis'' gis'' cis''' dis''' eis''') }
  \tuplet 10/4 { cis'''16->(_\markup{\italic dim.} gis'' eis'' cis'' gis' eis' gis' cis'' dis'' eis'') }
  \clef bass \tuplet 10/4 { cis''16( gis' eis' cis' gis eis gis cis' dis' eis') }
  \tuplet 7/4 { cis'16->( gis eis gis cis' dis' eis') } \clef treble |
  % 107 Piu mosso
  \tempo "Più mosso." 4 = 84
  \tuplet 6/4 { cis'16(\p fis gis cis' dis' eis') } \tuplet 6/4 { cis'( fis gis cis' dis' eis') } \tuplet 6/4 { cis'( fis gis cis' dis' eis') } \tuplet 6/4 { cis'( fis gis cis' dis' eis') } |
  % 108
  \tuplet 6/4 { cis'16( fis cis' d' e' fis') } \tuplet 6/4 { d'( fis b cis' dis' eis') } \tuplet 6/4 { cis'(\> fis gis cis' dis' eis') } \tuplet 6/4 { cis'( fis gis cis' dis' eis'\!) } |
  % 109
  \clef bass \tuplet 6/4 { cis'16(\pp gis eis cis dis e) } \tuplet 6/4 { eis( cis dis eis fis fisis) } \tuplet 6/4 { gis( eis fis gis ais bis) } \tuplet 6/4 { cis'( gis ais bis cis' dis') } \clef treble |
  % ---- edition p.33 ----
  % 110
  e'8(\ppp \tuplet 3/2 { a'16 b' c'') } \tuplet 6/4 { a'16( e' c' a' b' c'') } \tuplet 6/4 { a'16( e' c' a' b' c'') } \tuplet 6/4 { a'16( e' c' a' b' c'') } |
  % 111
  \tuplet 6/4 { a'16( e' c' a bes b) } \tuplet 6/4 { c'( a b c' d' dis') } \tuplet 6/4 { e'( c' d' e' fis' gis') } \tuplet 6/4 { a'( e' fis' gis' a' ais') } |
  % 112 [24]
  \tuplet 6/4 { b'16(\mf_\markup{\italic leggiere} cis'' b' e'' b' cis'') } \tuplet 6/4 { b'( dis'' ais' b' cis'' d'') } \tuplet 6/4 { b'( cis'' b' cis'' ais' b') } \tuplet 6/4 { ais'( cis'' gis' ais' b' c'') } |
  % 113
  \tuplet 6/4 { a'16( b' a' b' gis' a') } \tuplet 6/4 { gis'( b' fis' gis' a' b') } \tuplet 6/4 { gis'( a' gis' a' fis' gis') } \tuplet 6/4 { fis'( a' e' fis' gis' a') } |
  % 114
  \tuplet 6/4 { b'16(\< cis'' b' cis'' dis'' e'') } \tuplet 6/4 { gis''(\! fis'' gis'' fis'' gis'' fis'') } \tuplet 6/4 { gis''(\> fis'' gis'' eis'' d'' eis'') } \tuplet 6/4 { cis''(\! a' b' cis'' dis'' eis'') } |
  % 115
  \tuplet 6/4 { fis''16( e'' fis'' dis'' c'' dis'') } \tuplet 6/4 { b'( gis' a' b' c'' dis'') } \tuplet 6/4 { e''( dis'' e'' cis'' b' cis'') } \tuplet 6/4 { a'( fis' gis' a' b' cis'') } |
  % 116
  \tuplet 6/4 { dis''16(_\markup{\italic cresc.} b' cis'' dis'' e'' fis'') } \tuplet 6/4 { gis''( e'' fis'' gis'' a'' b'') } \tuplet 6/4 { cis'''(\f dis''' cis''' dis''' cis''' dis''') } \tuplet 6/4 { cis'''( gis'' ais'' b'' ais'' b'') } |
  % 117
  \tuplet 6/4 { c'''16(_\markup{\italic dim.} d''' c''' d''' c''' d''') } \tuplet 6/4 { c'''( g'' a'' ais'' a'' ais'') } \tuplet 6/4 { b''( cis''' b'' cis''' b'' cis''') } \tuplet 6/4 { b''( dis'' e'' fis'' e'' fis'') } |
  % ---- edition p.34 ----
  % 118
  \tuplet 6/4 { gis''16( a'' gis'' a'' gis'' a'') } \tuplet 6/4 { gis''( b' cis'' dis'' cis'' dis'') } \tuplet 6/4 { e''( fis'' e'' fis'' e'' fis'') } \tuplet 6/4 { e''( gis' a' ais' a' ais') } |
  % 119
  \tuplet 6/4 { b'16(\pp cis'' b' cis'' b' cis'') } \tuplet 6/4 { b'( dis' e' fis' e' fis') } \tuplet 6/4 { gis'( a' gis' a' gis' a') } \tuplet 6/4 { gis'( b cis' dis' cis' dis') } |
  % 120
  \tuplet 6/4 { e'16( \clef bass g a ais a ais) } \tuplet 6/4 { b( gis e cis dis cis) } \tuplet 6/4 { b,( g, a, ais, a, ais,) } \tuplet 6/4 { b,( gis, e, cis, dis, cis,) } |
  % 121
  b,4\trill_\markup{\italic cresc.} \grace { ais,16( b, cis) } b,4\trill \grace { ais,16( b, cis) }
  \tuplet 29/16 { b,32( cis dis e fis gis a b \clef treble cis' dis' e' fis' gis' a' b' cis'' dis'' e'' fis'' gis'' a'' b'' cis''' dis''' e''' fis''' gis''' a''' b''') } |
  % ---- edition p.35 ----
  % 122 [25]
  <c''' f''' c''''>8 r8 r4\fermata \bar ""
  \cadenzaOn
  % cadenza 1: m.g./m.d. figure and rising pairs (bass staff), RH silent
  \scaleDurations 2/3 { s8*7 }
  \scaleDurations 1/2 {
    s16*24
    s16*5 c'16([ e' f')] s16*2 c'16([ e' f')] f'16([ gis' a')]
  }
  \bar ";"
  % alternating chords (stems down = left hand, stems up = right hand)
  \scaleDurations 1/2 {
    \stemDown <e' gis'>16 \stemUp <f' a'>16[ <f' a'>]
    \stemDown <gis' b'>16 \stemUp <a' c''>16[ <a' c''>]
    \stemDown <b' e''>16 \stemUp <c'' f''>16[ <c'' f''>]
    \stemDown <e'' gis''>16 \stemUp <f'' a''>16[ <f'' a''>]
    \stemDown <gis'' b''>16 \stemUp <a'' c'''>16[ <a'' c'''>]
    \stemDown <b'' e'''>16 \stemUp <c''' f'''>16[ <c''' f'''>]
    \ottava #1
    \stemDown <e''' gis'''>16 \stemUp <f''' a'''>16[ <f''' a'''>]
    \stemDown <gis''' b'''>16 \stemUp <a''' c''''>16[ <a''' c''''>]
  }
  \set Timing.measurePosition = #ZERO-MOMENT \cadenzaOff \bar "|" \cadenzaOn \set Score.currentBarNumber = #123
  % 123 (p.35): orchestra chord; cadenza 2
  \scaleDurations 1/2 {
    \stemDown <b''' dis''''>16\ff \stemUp <c'''' e''''>16[ <c'''' e''''>]
    \stemDown <gis''' b'''>16 \stemUp <a''' c''''>16[ <a''' c''''>]
    \stemDown <b''' dis''''>16 \stemUp <c'''' e''''>16[ <c'''' e''''>]
    \stemDown <gis''' b'''>16 \stemUp <a''' c''''>16[ <a''' c''''>]
    \stemDown <b''' dis''''>16[ <c'''' e''''>] \stemUp <gis''' b'''>16[ <a''' c''''>]
    \stemDown <b''' dis''''>16[ <c'''' e''''>] \stemUp <gis''' b'''>16[ <a''' c''''>]
    \stemDown <b''' dis''''>16[ <c'''' e''''>] \stemUp <gis''' b'''>16[ <a''' c''''>]
    \stemDown <b''' dis''''>16[ <c'''' e''''>] \stemUp <gis''' b'''>16[ <a''' c''''>]
    \stemNeutral
    \repeat tremolo 8 { <b''' dis''''>16^\trill\> <c'''' e''''>16 }
  }
  \slashedGrace <b''' dis''''>8\! <c'''' e''''>4\p r4
  \ottava #0
  \set Timing.measurePosition = #ZERO-MOMENT \cadenzaOff \bar "|" \set Score.currentBarNumber = #124
  % 124-126: rolled chords, bass G - F# - F
  <c'' e'' g'' c''' e'''>1\arpeggio |
  <e' a' c'' e''>1\arpeggio |
  <c' dis' a' c''>1\arpeggio |
  % 127: ff arpeggio and descending run (free), trill
  \cadenzaOn
  \scaleDurations 1/2 { s8*6 a8[ b dis'( a')] a'2~ }
  \scaleDurations 2/5 {
    a'16[ eis' gis' fis' a' gis' b' a' cis'' b' a' gis' fis' eis' gis' fis'] \bar ""
    a'[ gis' fis' e' dis' cisis' e' dis' fis' e' dis' cisis' dis'-> cis' dis' cis'] \bar ""
    d'[->\< bis d' bis cis'-> b cis' b c'-> ais c' ais b-> a b ais] \bar ""
    b[-> a b ais b a b ais b a b]
  }
  a2\trill\f
  \set Timing.measurePosition = #ZERO-MOMENT \cadenzaOff \bar "|" \set Score.currentBarNumber = #128
  % ---- edition p.36 ----
  % 128
  \afterGrace a1\trill\fermata { a8[--^\markup{\italic rit.} gis-- a-- b-- a-- gis--] } |
  % 129-132 (= exposition 5-8; lower voice of 132 is a whole fis)
  << { \tuplet 3/2 4 { gis8\pp(^\markup{\bold "Adagio sostenuto. (Tempo I.)"} b e' gis' dis' e' gis' b' d' eis' gis' b') } |
       \tuplet 3/2 4 { cis'8( eis' gis' b' cis' eis' gis' a' c' dis' fis' a') } |
       \tuplet 3/2 4 { b8( dis' fis' a' b dis' fis' gis' b d' eis' gis') } |
       \tuplet 3/2 4 { ais8( cis' e' gis' a c' e' fis' a b dis' fis') } }
  \\ { gis1 | a1 | gis1 | fis1 } >> |
  % 133-136 (= exposition 9-12; 134 beat 2 has fis', 135 beat 2 has e')
  << { \tuplet 3/2 4 { gis8( b e' gis' dis' e' gis' b' d' eis' gis' b') } |
       \tuplet 3/2 4 { cis'8( eis' gis' b' cis' eis' fis' a' c' dis' fis' a') } |
       \tuplet 3/2 4 { b8( dis' fis' a' b dis' e' gis' b d' eis' gis') } |
       \tuplet 3/2 4 { ais8( cis' e' gis' ais cis' e' fis' a dis' b fis') } }
  \\ { gis1 | a1 | gis1 | gis2 fis2-- } >> |
  % 137 (3/2) = exposition 13
  \time 3/2
  << { \tuplet 3/2 4 { gis8( b e' gis' b e' gis\< b e' b'\> b e' cis'\< dis' a' b'\> b b'\!) } }
  \\ { gis1 a2 } >> |
  % 138 = exposition 14
  \time 4/4
  << { \tuplet 3/2 4 { gis8( b e' gis' b\< e' bis dis'\> fis' bis' dis' gis'\!) } } \\ { gis2 gis2 } >> |
  % 139 = exposition 15 (first note b here)
  << { \tuplet 3/2 4 { b8( e' gis' b' e' gis') } r8 d''8(\mf e'' d'') } \\ { g2 s2 } >> |
  % 140 (3/2) = exposition 16
  \time 3/2
  cis''8(-- d''--) e''4--
  << { \tuplet 3/2 4 { cis'8(\< e' a' a' e' a') d'(\> f' gis' d'' e' gis'\!) } } \\ { cis'2 d'2 } >> |
  % 141 = exposition 17
  \time 4/4
  << { \tuplet 3/2 4 { cis'8(\< e' a' cis'' e' a') b(\> cis' g' cis'' cis' g'\!) } } \\ { cis'2 b2 } >> |
  % 142 = exposition 18
  << { \tuplet 3/2 { gis8( cis' e' } gis'8\mf bis' cis''8 b' c'' ais') } \\ { gis2 s2 } >> |
  % 143 (3/2) = exposition 19
  \time 3/2
  << { \tuplet 3/2 4 { gis8(\p b e' gis' b e' gis b e' b' dis' e' cis'\< dis' a' b'\> b b'\!) } }
  \\ { gis2 s2 a2 } \\ { b'8 s8 s4 s1 } >> |
  % 144 (3/2) = exposition 20, cresc.
  << { \tuplet 3/2 4 { b8(_\markup{\italic cresc.} e' gis' b' e' gis') b( fis' gis' b' b fis') gis( b fis' cis'' b eis') } }
  \\ { gis2 gis2 gis2 } >> |
  % 145 = exposition 21
  \time 4/4
  << { \tuplet 3/2 4 { a8( cis' fis' cis'' cis' fis') c'( e' fis' c'' dis' fis') } } \\ { a2 c'2 } >> |
  % 146 = exposition 22
  << { \tuplet 3/2 4 { b8(\< e' gis' b' e' gis') b(\> cis' eis' b' cis' eis'\!) } } \\ { b2 b2 } >> |
  % 147
  << { \tuplet 3/2 4 { ais8(_\markup{\italic dim.} e' ais' a e' a' a^\markup{\italic rit.}\< dis' a' b' dis'' b''\!) } } \\ { ais4 a4 a2 } >> |
  % 148 [27] a tempo
  <e'' gis'' b'' e'''>4--(^\markup{\bold "a tempo"} <gis'' b'' e''' gis'''>4) <dis'' gis'' b'' dis'''>4--( <gis'' b'' dis''' gis'''>4) |
  % 149
  <cis'' gis'' b'' cis'''>4--( <gis'' b'' cis''' gis'''>4) <c'' e'' a'' c'''>4--( <fis'' a'' c''' fis'''>4) |
  % 150
  <b' e'' gis'' b''>4--( <e'' gis'' b'' e'''>4) <b' dis'' gis'' b''>4--(\< <dis'' gis'' b'' dis'''>4\!) |
  % 151
  <b' cis'' gis'' b''>4--( <cis'' gis'' b'' cis'''>4) <a' c'' e'' a''>4--(\> <c'' e'' a'' c'''>4\!) |
  % ---- edition p.37 ----
  % 152
  <gis' cis'' e'' gis''>4--( <cis'' e'' gis'' cis'''>4) <g' cis'' e'' g''>4--(\> <cis'' e'' g'' cis'''>4)\! |
  % 153
  <fis' a' cis'' e'' fis''>4--( <cis'' e'' a'' cis'''>4) <fis' a' b' dis'' fis''>4--(\> <b' dis'' fis'' a'' b''>4)\! |
  % 154
  <gis' b' e'' gis''>4--( <b' e'' gis'' b''>4) <gis' cis'' e'' gis''>4--( <cis'' e'' gis'' cis'''>4) |
  % 155
  <fis' ais' cis'' e'' fis''>4--( <cis'' e'' fis'' cis'''>4) <g' a' c'' d'' g''>4--( <c'' d'' g'' c'''>4) |
  % 156
  <gis' b' e'' gis''>4--( <b' e'' gis'' b''>4) <gis cis' e' gis'>4--( <cis' e' gis' cis''>4) |
  % 157
  <fis a c' e' fis'>4--( <c' e' a' c''>4) <fisis a b dis' fisis'>4--(\> <b dis' fisis' b'>4)\! |
  % 158
  <gis b e' gis'>4--( <b e' gis' b'>4) <gis b>4--( <e b e'>4) |
  % 159
  \clef bass <e gis>4--( <e b>2.) |
  % 160
  \clef treble s2 s8\< b8[-- e'-- fis'--] |
  % 161
  << { gis'2--\mf a'4..-- gis'16-- } \\ { r4 \after 2 \! <a cis'>2.\> } >> |
  % 162
  <gis b e' gis'>1\arpeggio\p\fermata \bar "|."
}
lhAll = {
  % ---- edition p.25 ----
  <e, b,>1 |
  << { cis2~ \tuplet 3/2 { cis4 c8~ } c4 } \\ { e,1 } >> |
  << { b,2~ \tuplet 3/2 { b,4 d8~ } d4 } \\ { e,1 } >> |
  << { cis4~ cis8 c~ c4 \tuplet 3/2 { b,8 b,4 } } \\ { e,1 } >> |
  <e, b,>1 |
  << { cis2~ \tuplet 3/2 { cis4 c8~ } c4 } \\ { e,1 } >> |
  << { b,2~ \tuplet 3/2 { b,4 d8~ } d4 } \\ { e,1 } >> |
  << { cis2~ cis8 c b,4 } \\ { e,1 } >> |
  \time 3/2 <e, b,>1 <e, a, cis>2 |
  \time 4/4 <e, cis>2 <e, bis,>2 |
  << { s2 \tuplet 3/2 4 { b8( gis' d' b d' e) } } \\ { <e, b,>2 s2 } >> |
  % ---- edition p.26 ----
  % 16
  \time 3/2
  \tuplet 3/2 4 { a8( a' e' cis' e' a) } e,1 |
  % 17
  \time 4/4
  << { e2( cis2) } \\ { e,1 } >> |
  % 18
  << { r4 \tuplet 3/2 4 { r8 e'( gis') cis'( e' gis') c'( e' gis') } } \\ { cis2 s2 } \\ { e,1 } >> |
  % 19
  \time 3/2
  <e, b,>1 <e, b,>2 |
  % 20
  <e, b,>2 <d, d>2 <cis, cis>2 |
  % 21
  \time 4/4
  << { cis4( fis e2) } \\ { fis,2 a,2 } >> |
  % 22
  << { e2 eis2 } \\ { gis,2 cis,2 } >> |
  % 23
  << { cis4( c b,2) } \\ { fis,2 b,,2 } >> |
  % 24
  <e, b,>8 r8 r4 r2 |
  R1 | R1 |
  % 27
  r2 \clef treble e'4(\mf fis' |
  % 28
  \time 3/2
  gis'4 gis'~ gis'8 gis' fis' gis' gis' a' fis' e') |
  % 29
  \time 4/4
  gis'2 gis'8 fis'-- gis'-- fis'-- |
  % 30
  gis'4 \tuplet 3/2 4 { gis'8(\p e' gis' b gis' d' \clef bass b d' e) } |
  % ---- edition p.27 ----
  % 31 (3/2)
  \clef bass \tuplet 3/2 { e,8( e a) } \clef treble e'4~ e'8 e' d' e' e' f' dis' cis' |
  % 32
  e'2~ e'8 dis'--( e'-- dis'--) |
  % 33
  << { e'4--~ \tuplet 3/2 4 { e'8\mf e'( gis') cis'( e' gis') c'( e' gis') } } \\ { s4 s4 cis'4 c'4 } >> |
  % 34 (3/2)
  \tuplet 3/2 { b8( e b } gis'4~) gis'8 gis'( fis' gis' gis' a' fis' e' |
  % 35 (3/2)
  gis'2~ gis'8 gis' fis' gis' gis' a' fis' eis' |
  % 36
  fis'2~ fis'8 gis' e' dis') |
  % 37
  e'4 b'4--( ais'8-- gis'-- gis'-- ais'--) |
  % 38
  fis'4( gis'4) e'4.( dis'8) |
  % 39
  \clef bass
  << { \tuplet 3/2 { fis8 s4 } s2. } \\ { <b,, fis,>1\arpeggio } >> |
  % 40
  b,,1 |
  % 41
  b,,1 |
  % 42
  b,,1 |
  % 43
  << { fis,4~ \tuplet 3/2 { fis,8 g,4~ } \tuplet 3/2 { g,4 fis,8~ } fis,4 } \\ { b,,1 } >> |
  % 44
  << { fis,4~ \tuplet 3/2 { fis,8 g,4~ } \tuplet 3/2 { g,4 fis,8~ } fis,4 } \\ { b,,1 } >> |
  % ---- edition p.28 ----
  % 45
  <b,, fis,>2~ <b,, fis,>8 r8 r4 |
  % 46
  \tuplet 3/2 4 { fis8( b dis' fis' fis b d' fis' fis b d' fis') } |
  % 47
  \tuplet 3/2 4 { fis8(\mf b d' cis' d' b) gis'( a' d' cis' d' b) } |
  % 48
  \tuplet 3/2 4 { fis'8( gis' d' b d' a) b( d' a gis d cis) } |
  % 49
  \tuplet 3/2 4 { fis,8( cis a d' cis' a gis' fis' a d' cis' cis) } |
  % 50
  \tuplet 3/2 4 { fis,8( cis a) d'4--( a8) cis'4--( fis8) b4--( d8) } |
  % 51
  \tuplet 3/2 4 { <b,, fis, dis>8( fis b cis' b fis) b( a fis dis cis b,) } |
  % 52
  \tuplet 3/2 4 { e'8( dis' cis' b cis' a) cis'( b a gis a, gis,) } |
  % 53
  \tuplet 3/2 4 { cis,8( gis, e a gis e dis' cis' e a gis gis,) } |
  % 54
  \tuplet 3/2 4 { cis,8( gis, e) a4--( e8) gis4--( cis8) e4--( gis,8) } |
  % 55
  r8 a,( g a,) r8 g( d' g) |
  % 56
  r8 a( cis' a) \clef treble r8 d'( gis' d') \clef bass |
  % 57
  r8 a,( g a,) r8 g( d' g) |
  % 58
  r8 a( cis' a) \clef treble r8 e'( a' cis') \clef bass |
  % 59
  r8 a,( f a,) r8 f( cis' f) |
  % 60
  r8 a( d' a) \clef treble r8 d'( a' d') \clef bass |
  % ---- edition p.29 ----
  % 61
  r8 a,( f a,) r8 f( cis' f) |
  % 62
  r8 a( d' a) \clef treble r8 d'( a' d') \clef bass |
  % 63
  << { \tuplet 3/2 4 { a,8(\mf e g a cis' g') bes( g' d' bes d' e) } } \\ { s2 bes2 } >> |
  % 64
  << { \tuplet 3/2 4 { a,8( e g a cis' g') bes( g' cis' bes cis' g) } } \\ { s2 bes2 } >> |
  % 65
  << { \tuplet 3/2 4 { a,8(_\markup{\italic cresc.} f c' \clef treble c' f' a') cis'( bes' g' cis' g' a) } } \\ { s2 cis'2 } >> \clef bass |
  % 66
  << { \tuplet 3/2 4 { a,8( f c' \clef treble c' f' a') d'( a' f' d' f' a) } } \\ { s2 d'2 } >> \clef bass |
  % 67
  \tuplet 3/2 4 { a,,8( a, e cis' e e) <g, e>( b \clef treble cis'~ <cis' b'>-- e' cis') } \clef bass |
  % 68
  \tuplet 3/2 4 { <fis, e>8( ais \clef treble ais~ <ais ais'>-- e' ais) \clef bass b,( a \clef treble d' <f' a'>-- d' a) } \clef bass |
  % 69
  \tuplet 3/2 4 { <e, gis>8\arpeggio(\p b d' gis' c' d') b( d' gis' d' a gis) } |
  % 70
  \tuplet 3/2 4 { g8( c' e' fis c' e') b( a b gis d' e') } |
  % 71
  \tuplet 3/2 4 { a,8(\mf e c' b c' a) fis'( g' c' b c' a) } |
  % 72
  \tuplet 3/2 4 { e'8( fis' c' a c' g) a( c' g fis c b,) } |
  % 73
  \tuplet 3/2 4 { e,8( b, g c' b g fis' e' g c' b b,) } |
  % 74
  \tuplet 3/2 4 { e,8( b, g) c'4--( g8) b4--( e8) a4--( c8) } |
  % ---- edition p.30 ----
  % 75
  \tuplet 3/2 4 { <e, b, g>8( b e' fis' e' b) e'( d' b g fis e) } |
  % 76
  \tuplet 3/2 4 { d'8( cis' b a b g) b( a g fis g, fis,) } |
  % 77
  \tuplet 3/2 4 { b,,8( fis, d g fis d cis' b d g fis fis,) } |
  % 78
  \tuplet 3/2 4 { b,,8( fis, d) g4--( d8) fis4--( b,8) d4--( fis,8) } |
  % 79
  r8 g,( f g,) r8 f( c' f) |
  % 80
  r8 g( b g) \clef treble r8 c'( fis' c') \clef bass |
  % 81
  r8 g,( f g,) r8 f( c' f) |
  % 82
  r8 g( b g) \clef treble r8 d'( g' b) \clef bass |
  % 83
  r8 g,( es g,) r8 es( b es) |
  % 84
  r8 g( c' g) \clef treble r8 c'( g' c') \clef bass |
  % 85
  r8 g,( es g,) r8 es( b es) |
  % 86
  r8 g( c' g) \clef treble r8 c'( g' c') \clef bass |
  % 87
  << { \tuplet 3/2 4 { g,8(\f d f g b f') as( f' c' as c' d) } } \\ { s2 as2 } >> |
  % 88
  << { \tuplet 3/2 4 { g,8( d f g b f') as( f' b as b f) } } \\ { s2 as2 } >> |
  % 89
  << { \tuplet 3/2 4 { g,8( es bes bes es' g') b( as' f' b f' f) } } \\ { s2 b2 } >> |
  % 90
  << { \tuplet 3/2 4 { g,8( es bes bes es' g') c'( g' es' c' es' g) } } \\ { s2 c'2 } >> |
  % 91
  \tuplet 3/2 4 { g,,8( g, d b d d) <f, d>( a \clef treble b~ <b a'>-- d' b) } \clef bass |
  % 92
  \tuplet 3/2 4 { <e, d>8( gis \clef treble gis~ <gis gis'>-- d' gis) \clef bass a,( g c' <es' g'>-- c' g) } |
  % 93
  \tuplet 3/2 { d,8(\p d d } d'16 c' b c' b a e a e d a, d) |
  % 94
  a,16( d, r a fis' e' d' e' d' c' g c' a g d g) |
  % 95
  d16( d, r a g' fis' e' fis' e' d' b d' a g e g) |
  % 96
  e16( d, r a a' g' fis' e' d' e' c' a g a fis e) |
  % ---- edition p.31 ----
  % 97
  dis16( b, fis, b,,) b16( a gis a gis b a gis fis gis fis e) |
  % 98
  b,16( b,,) r16 fis16( dis' cis' b cis' b dis' cis' b a b a gis) |
  % 99
  cis16( b,,) r16 a16( fis' e' dis' e' dis' fis' e' dis' cis' dis' cis' b) |
  % 100
  e16( b,) r16 a16( a' gis' fis' dis' cis' b a fis dis cis b, a,) |
  % 101
  a,,16(\p a, e a cis'_\markup{\italic cresc.} b a gis gis a fis e dis e cis a,) |
  % 102
  fis,16( d a d a d' r a d' a d a d fis, d fis,) |
  % 103
  b,,16( fis, d b,) fis( d' r fis d' fis' d' fis) fis( d' fis b,) |
  % 104
  a,,16( a, cis cis') r16 cis'( cis a,) fis,,16( fis, cis dis) a( cis' fis' dis') |
  % 105
  cis,,8->\ff cis,8-> \tuplet 26/12 { <gis, eis>16( <cis gis> <eis cis'> <gis eis'> <b gis'> <bis a'>
    cis' gis cis' eis' \clef treble gis' b' bis'
    cis'' gis' cis'' eis'' gis'' \ottava #1 b'' bis''
    cis''' gis'' cis''' eis''' fis''' gis''') } |
  % 106
  \tuplet 10/4 { eis'''16( cis''' gis'' \ottava #0 eis'' cis'' gis' cis'' eis'' fis'' gis'') }
  \tuplet 10/4 { eis''16( cis'' gis' eis' cis' gis cis' eis' fis' gis') }
  \clef bass \tuplet 10/4 { eis'16( cis' gis eis cis gis, cis eis fis gis) }
  \tuplet 7/4 { eis16( cis gis, cis eis fis gis) } |
  % 107
  \tuplet 6/4 { eis16( gis, cis eis fis gis) } \tuplet 6/4 { eis( gis, cis eis fis gis) } \tuplet 6/4 { eis( gis, cis eis fis gis) } \tuplet 6/4 { eis( gis, cis eis fis gis) } |
  % 108
  \tuplet 6/4 { eis16( gis, eis fis gis a) } \tuplet 6/4 { fis( b, d eis fis gis) } \tuplet 6/4 { eis( gis, cis eis fis gis) } \tuplet 6/4 { eis( gis, cis eis fis gis) } |
  % 109
  eis8 \tuplet 3/2 { b,16( ais, a,) } <cis, gis,>8 \tuplet 3/2 { cis16( dis d) } <cis eis>8 \tuplet 3/2 { eis16( fis gis) } eis8 \tuplet 3/2 { gis16( ais b) } |
  % ---- edition p.33 ----
  % 110
  <a c'>8 \tuplet 3/2 { c'16( d' e') } a8 \tuplet 3/2 { c'16( d' e') } a8 \clef treble \tuplet 3/2 { c''16( d'' e'') } fis'8 \tuplet 3/2 { c''16( d'' e'') } |
  % 111
  fis'8 \clef bass \tuplet 3/2 { g16( fis f) } <a, e>8 \tuplet 3/2 { a16( bes b) } <a c'>8 \tuplet 3/2 { c'16( d' e') } c'8\< r8\! |
  % 112
  b,,4 r4 r8 <a cis' eis'>8-. <a cis' fis'>8-. r8 |
  % 113
  r8 <gis b dis'>8-. <gis b e'>8-. r8 r8 <a cis'>8-. <a c'>8-. r8 |
  % 114
  r8 <gis b e'>8-. <e' gis'>8-. r8 r8 <gis d' eis'>8-. <a cis'>8-. r8 |
  % 115
  r8 <fis c' dis'>8-. <gis b>8-. r8 r8 <e b cis'>8-. <fis a>8-. r8 |
  % 116
  r8 <fis a dis'>8-. <gis b e'>8-. r8 \clef treble r8 <g' ais' e''>8-. <gis' b' eis''>8-. r8 |
  % 117
  r8 <g' a' dis''>8-. <g' ais' e''>8-. r8 r8 <b' e'' g''>8-. <b' e'' gis''>8-. r8 |
  % ---- edition p.34 ----
  \clef treble
  % 118
  r8 <gis' b' dis''>8-. <gis' b' e''>8-. r8 r8 <e' gis' bis'>8-. <e' gis' cis''>8-. r8 |
  % 119
  r8 <b e' g'>8-. <b e' gis'>8-. r8 r8 <gis b dis'>8-. <gis b e'>8-. \clef bass r8 |
  % 120
  r8 <cis e>8-. <b, e>8-. r8 r8 <cis, e,>8-. <b,, e,>8-. r8 |
  % 121
  b,,4\trill \grace { ais,,16( b,, cis,) } b,,4\trill \grace { ais,,16( b,, cis,) }
  \tuplet 29/16 { b,,32( cis, dis, e, fis, gis, a, b, cis dis e fis gis a b \clef treble cis' dis' e' fis' gis' a' b' cis'' dis'' e'' fis'' gis'' a'' b'') } |
  % ---- edition p.35 ----
  \clef bass r8 r8 r4\fermata \bar ""
  \cadenzaOn
  \scaleDurations 2/3 {
    a,,8->[\f^\markup{\italic m.g.} c,-> f,->] gis,->[^\markup{\italic m.d.} a,-> b,->] c8
  }
  \scaleDurations 1/2 {
    c,16([ f,)] a,([ b, c)] c([ e f)]
    a,16([ c)] c([ e f)] f([ gis a)]
    c16([ f)] f([ gis a)] a([ b c')]
    f16([ a)] a([ b c')] s16*3 a16([ c')] s16*6
  }
  \scaleDurations 1/2 { s16*24 }
  \set Timing.measurePosition = #ZERO-MOMENT \cadenzaOff \bar "|" \cadenzaOn
  \scaleDurations 1/2 { s16*28 s1 }
  \grace s8 s4 s4
  \set Timing.measurePosition = #ZERO-MOMENT \cadenzaOff \bar "|"
  <g,, g, e g c' e' g'>1\arpeggio\p |
  <fis,, fis, c e a c'>1\arpeggio\mf |
  <f,, f, c dis a>1\arpeggio\f |
  \cadenzaOn
  \scaleDurations 1/2 {
    \ottava #-1 b,,,8[\ff \ottava #0 b,, fis, b, dis fis] s8*4 s2
  }
  \scaleDurations 2/5 { s16*59 }
  s2
  \set Timing.measurePosition = #ZERO-MOMENT \cadenzaOff \bar "|"
  % ---- edition p.36 ----
  % 128
  r1\fermata |
  % 129-132
  <e,, e,>1~ | <e,, e,>1 | <e,, e,>1~ | <e,, e,>1 |
  % 133-136 (= exposition 9-12)
  <e, b,>1 |
  << { cis2~ \tuplet 3/2 { cis4 c8~ } c4 } \\ { e,1 } >> |
  << { b,2~ \tuplet 3/2 { b,4 d8~ } d4 } \\ { e,1 } >> |
  << { cis2~ cis8 c b,4 } \\ { e,1 } >> |
  % 137-139
  \time 3/2 <e, b,>1 <e, a, cis>2 |
  \time 4/4 <e, cis>2 <e, bis,>2 |
  << { s2 \tuplet 3/2 4 { b8( gis' d' b d' e) } } \\ { <e, b,>2 s2 } >> |
  % 140
  \time 3/2
  \tuplet 3/2 4 { a8( a' e' cis' e' a) } e,1 |
  % 141
  \time 4/4
  << { e2( cis2) } \\ { e,1 } >> |
  % 142
  << { r4 \tuplet 3/2 4 { r8 e'( gis') cis'( e' gis') c'( e' gis') } } \\ { cis2 s2 } \\ { e,1 } >> |
  % 143-144
  \time 3/2
  <e, b,>1 <e, b,>2 |
  <e, b,>2 <d, d>2 <cis, cis>2 |
  % 145-147
  \time 4/4
  << { cis4( fis e2) } \\ { fis,2 a,2 } >> |
  << { e2 eis2 } \\ { gis,2 cis,2 } >> |
  << { cis4( c b,2) } \\ { fis,2 b,,2 } >> |
  % 148
  \tuplet 5/4 { e,,16(\f e, b, gis e' } \tuplet 5/4 { gis' e' gis b, e,) }
  \tuplet 5/4 { e,,16( e, b, gis dis' } \tuplet 5/4 { gis' dis' gis b, e,) } |
  % 149
  \tuplet 5/4 { fis,,16( fis, cis gis b } \tuplet 5/4 { gis' cis' b gis cis) }
  \tuplet 5/4 { a,,16( a, e a c' } \tuplet 5/4 { fis' c' a fis e) } |
  % 150
  \tuplet 5/4 { e,,16(\mf e, b, e gis } \tuplet 5/4 { e' b gis e b,) }
  \tuplet 5/4 { e,,16( e, b, dis gis } \tuplet 5/4 { dis' b gis dis b,) } |
  % 151
  \tuplet 5/4 { a,,16( a, eis b cis' } \tuplet 5/4 { gis' cis' b gis eis) }
  \tuplet 5/4 { a,,16( a, e a c' } \tuplet 5/4 { fis' c' a fis e) } |
  % ---- edition p.37 ----
  % 152
  \tuplet 5/4 { cis,16( gis, e gis cis' } \tuplet 5/4 { e' cis' gis e gis,) }
  \tuplet 5/4 { a,,16( a, e g cis' } \tuplet 5/4 { e' cis' g e a,) } |
  % 153
  \tuplet 5/4 { fis,,16( fis, e a cis' } \tuplet 5/4 { e' cis' a fis e) }
  \tuplet 5/4 { b,,16( b, fis a b } \tuplet 5/4 { dis' b a fis b,) } |
  % 154
  \tuplet 5/4 { e,,16( e, b, gis b } \tuplet 5/4 { e' b gis b, e,) }
  \tuplet 5/4 { e,,16( e, cis gis cis' } \tuplet 5/4 { e' cis' gis cis e,) } |
  % 155
  \tuplet 5/4 { e,,16( e, cis fis ais } \tuplet 5/4 { e' ais fis cis e,) }
  \tuplet 5/4 { e,,16( e, c g a } \tuplet 5/4 { e' a g c e,) } |
  % 156
  \tuplet 5/4 { e,,16( e, b, gis b } \tuplet 5/4 { e' b gis b, e,) }
  e,,16( e, cis gis~ gis gis cis e,) |
  % 157
  e,,16( e, c a~ a a c e,) e,,16( e, b, fisis~ fisis fisis b, e,) |
  % 158
  e,,16( e, b, gis~ gis gis b, e,) e,,16( e, b, gis~ gis gis b, e,) |
  % 159
  e,,16( e, b, gis~ gis gis b, e,) e,,16( e, b, gis~ gis gis b, e,) |
  % 160
  e,,8[ e,-- b,-- e-- gis--] s4. |
  % 161
  r4 b,,2. |
  % 162
  <e, b,>1\arpeggio\fermata \bar "|."
}

\score {
  \new PianoStaff <<
    \new Staff = "up" { \clef treble \key e \major \time 4/4 \set Score.currentBarNumber = #5 \set Score.tempoHideNote = ##t
      \tempo "Adagio sostenuto" 4 = 56 \rhAll }
    \new Staff = "down" { \clef bass \key e \major \time 4/4 \lhAll }
  >>
  \layout { }
  \midi { }
}
