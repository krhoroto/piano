\version "2.24.0"
%% Jules Massenet, Thaïs: Méditation (1894), transcription pour piano seul
%% Paris: Heugel & Cie (public domain; IMSLP #10360).
%% Transcribed for Moonlight by hand from the page images, bar by bar, and compared with an
%% Audiveris OMR reading of the same edition. This transcription is dedicated to the public domain (CC0 1.0).
\header {
  title = "Méditation (Thaïs)" composer = "Jules Massenet"
  source = "Heugel & Cie, Paris — transcription pour piano seul (IMSLP #10360)"
  license = "Public Domain (edition); transcription CC0 1.0"
  maintainer = "Moonlight (hand transcription, checked against Audiveris OMR)"
}
% bars 1-19
rhA = {
  \tempo "Andante religioso"
  fis''2~\pp^\markup\italic "Très soutenu" fis''8( d'' \tuplet 3/2 { a'8 d'' fis'' } |
  b''2 cis'''4 d''' |
  d''4. e''8 \tuplet 5/4 { fis''16 g'' fis'' e'' fis'' } a''8 a' |
  b'2. cis''8 d'' |
  fis''8 e'' g''2 dis''8 e'' |
  fis''8\< g'' a'' b'' b''4--\> b'4-.\! |
  cis''2\p d''4 e''16 d'' cis'' d'' |
  e''2\< \grace { f'16[ bes'] } f''2--\sf^\markup\bold "rall.") |
  \tempo "a Tempo"
  fis''2~\ppp^\markup\italic "subito" fis''8( d'' \tuplet 3/2 { a'8 d'' fis'' } |
  b''2 cis'''4 d''' |
  fis''2~ fis''8. d''16 a'\< d'' fis'' a''\! |
  c'''2^\markup\italic "Cresc." d'''4 e''' |
  \grace dis''16 fis'''2^^\f~ fis'''8 dis''' \tuplet 3/2 { b''8 fis'' dis'' } |
  \tuplet 3/2 { a''4 g''8 } \tuplet 3/2 { e''8 b' g' } \tuplet 3/2 { fis''4\> e''8 } \tuplet 3/2 { b'8 g' e'\! } |
  \tuplet 3/2 { d''4--\p a'8 } \tuplet 3/2 { fis'8 d' a } a4 cis'8 d') |
}

rhB = {
  << { e'2--^\markup\italic "dol." fis'4^\markup\italic "Cresc." g' |
       e'4-- fis'4-- b4-- e'4-- |
       d'2--\p^\markup\bold "rall."  cis'2-- } \\
     { r8 b8 g b~ b b e' b~ |
       b8 g b g~ g e g b~ |
       b8 g e b~ b b a g } >> |
  \tempo "a Tempo"
  d'1 |
}
lhA = {
  << { d,8 a, d fis a d' fis' d' } \\ { <d,, d,>1\arpeggio_\markup "2 Ped." } >> |
  << { d,8 a, d fis a d' fis' a' } \\ { d,1 } >> |
  << { d,8 a, d fis a d' fis' d' } \\ { d,1 } >> |
  << { g,8 d g b d' g' d' b } \\ { g,1 } >> |
  << { e,8 b, e g b e' g' e' } \\ { e,1 } >> |
  << { e,8 b, d g b d' g' d' } \\ { e,1 } >> |
  << { a,8 e g cis' b, d g d' } \\ { a,2 b, } >> |
  << { cis8 g a e' des\sustainOn f bes f' } \\ { cis2 des2 } >> |
  << { d,8\sustainOff a, d fis a d' fis' d' } \\ { d,1_\markup "2 Ped." } >> |
  << { d,8 a, d fis a d' fis' a' } \\ { d,1 } >> |
  << { d,8 a, d fis a d' fis' d' } \\ { d,1 } >> |
  << { e,8 g, c e e g c' e' } \\ { e,1 } >> |
  << { b,,8 fis, b, dis fis b dis' fis' } \\ { b,,1-> } >> |
  << { e,8 b, e g b g' e' b } \\ { e,1 } >> |
  << { a,,8 a, d fis a, d fis a } \\ { a,,1 } >> |
  << { a,1~ | a,4 a,2. } \\ { a,,1~ | a,,1 } >> |
  <a,, a,>1\arpeggio_\markup\italic "Dim." |
  << { d,8 a, d fis a d' fis' a' } \\ { <d, fis>1 } >> |
}

rhC = {
  c''2~--\mf c''8( g' a' e') |
  << { <e' g'>4\arpeggio fis'2 \tuplet 3/2 { ais'8\< cis'' e''\! } } \\ { ais1 } >> |
  \grace d'16 e''2~\f e''8 b' cis'' g' |
  << { <g' b'>4\arpeggio\< a'2\> \tuplet 3/2 { cis''8\! e''\< g''\! } } \\ { cis'1 } >> |
}
lhC = {
  << { e,8 g, c e e g c' g } \\ { e,1 } >> |
  << { fis,8 cis e fis ais cis' e' cis' } \\ { fis,1 } >> |
  << { g,8 b, e g g b e' b } \\ { g,1 } >> |
  << { a,8 e g a cis' e' g' e' } \\ { a,1 } >> |
}

rhD = {
  g''4.\f^\markup\bold "appassionato" a''8 b''--( fis''-- d''-- b'--) |
  e''8.\< fis''16 \tuplet 5/4 { e''16 dis'' e'' fis'' g''\! } g''8--\> e''-- c''-- g'--\! |
  \tempo "calmato"
  << { bes'2(\p a'4 g'4) } \\ { r8 e' bes e'~ e' e' bes e' } \\ { <bes e'>1 } >> |
  a''4^\markup\italic "dol." g''8 f'' e''4 d''8 c'' |
}
lhD = {
  << { b,8 d g d' b, fis b d' } \\ { b,2 b, } >> |
  << { c8 e a e' c g c' e' } \\ { c2 c } >> |
  <c, c>1\arpeggio |
  << { c,8 e bes c' e' g' bes' e' } \\ { c,1 } >> |
}

rhE = {
  d'''4.( c'''8 a''4. c'''8 |
  e'''4.^\markup\italic "Cresc." d'''8 c'''4 a''8 c''') |
  \tempo "Poco più appassionato"
  \grace f''16 f'''4.--\f( e'''8-- g'''-- f'''-- c'''-- aes''-- |
}
lhE = {
  << { c,8 a, c f a c' f' a' } \\ { c,1 } >> |
  << { a,8 c f a c' f' a' f' } \\ { a,1 } >> |
  << { des8 f bes f' c f aes c' } \\ { des2-^ c-^ } >> |
}

rhF = {
  f''8--^\markup\italic "Très expressif" e''-- g''-- f''-^~ f'' c''-- aes'-- f'--) |
  \tempo "Più mosso agitato"
  << { f'8..-^\f e'32 e'4~ e'8 f'4-^ f'8 } \\ { r8 <bes des'>4.~ <bes des'>2 } >> |
  << { f'8..-^ e'32 e'4~ e'8 f'4-^ f'8-^ } \\ { r8 <bes des'>4. c'2 } >> |
}
lhF = {
  << { bes,8 f bes des' aes, c f c' } \\ { bes,2-^ aes,-^ } >> |
  << { f8.. e32 e4~ e8 f4 f8 } \\ { g,,8-> g, bes, des f,,8-> f, bes, des } \\ { g,,2 f,,2 } >> |
  << { f8.. e32 e4~ e8 f4 f8 } \\ { g,,8-> g, bes, des aes,,8-> aes, c f } \\ { g,,2 aes,,2 } >> |
}

rhG = {
  << { f'8..-^ e'32 e'4~ e'8 g'4-^ bes'8-^ } \\ { <a cis'>1\arpeggio\sff } >> |
  << { bes'8.-^[ e''16] e'16\< g' bes' cis'' e''8--\! f''-- fis'' g'' } \\ { <d' g'>2\arpeggio\sff g'8 bes'4 cis''8 } >> |
  << { g''8(^\markup\italic "Très expressif, cédez un peu" fis'' f'' e'' g''-- a''-- ais''-- b''--) } \\ { <g' cis''>1\arpeggio\sf } >> |
}
lhG = {
  << { r8 a, e g bes cis' e' g' } \\ { <a,, a,>1\arpeggio } >> |
  << { r8 g bes cis' s2 } \\ { <a,, a,>1\arpeggio } >> |
  <a e'>1\arpeggio |
}

% bars 37-49
rhH = {
  b''4.-^\p(_\markup\bold "rall." g''8--~ g'' e''4-- cis''8) |
  \tempo "a Tempo 1°"
  fis''2--~\pp fis''8( d'' \tuplet 3/2 { a'8 d'' fis'' } |
  b''2 cis'''4 d''' |
  d''4. e''8 \tuplet 5/4 { fis''16 g'' fis'' e'' fis'' } a''8 a' |
  b'2. cis''8 d'' |
  fis''8 e'' g''2 dis''8 e'' |
  fis''8\< g'' a'' b''\! b''4--\> b'4\! |
  cis''2\p d''4 e''16 d'' cis'' d'' |
  e''2\< \grace { f'16[ bes'] } f''2--\f^\markup\bold "rall.") |
  \tempo "a Tempo"
  fis''2~\pp fis''8( d'' \tuplet 3/2 { a'8 d'' fis'' } |
  b''2 cis'''4 d''' |
  fis''2~ fis''8. d''16 a'\< d'' fis'' a''\! |
  c'''2^\markup\italic "Cresc." d'''4 e''') |
}
lhH = {
  R1 |
  << { d,8 a, d fis a d' fis' d' } \\ { <d,, d,>1\arpeggio } >> |
  << { d,8 a, d fis a d' fis' a' } \\ { d,1 } >> |
  << { d,8 a, d fis a d' fis' d' } \\ { d,1 } >> |
  << { g,8 d g b d' g' d' b } \\ { g,1 } >> |
  << { e,8 b, e g b e' g' e' } \\ { e,1 } >> |
  << { e,8 b, d g b d' g' d' } \\ { e,1 } >> |
  << { a,8 e g cis' b, d g d' } \\ { a,2 b, } >> |
  << { cis8 g a e' des\sustainOn f bes f' } \\ { cis2 des2 } >> |
  << { c8\sustainOff fis a d' fis' d' a fis } \\ { c1_\markup "2 Ped." } >> |
  << { b,8 d g d' g' d' g d } \\ { b,1 } >> |
  << { a,8 d fis a d' a fis d } \\ { a,1 } >> |
  << { g,8 e g c' e g c' e' } \\ { g,1 } >> |
}

% bars 50-69
rhI = {
  \grace dis''16 fis'''2^^\f~ fis'''8 dis''' \tuplet 3/2 { b''8 fis'' d'' } |
  \tuplet 3/2 { a''4 g''8 } \tuplet 3/2 { e''8 b' g' } \tuplet 3/2 { fis''4 e''8 } \tuplet 3/2 { b'8 g' e' } |
  \tuplet 3/2 { d''4--\p a'8 } \tuplet 3/2 { fis'8 d' a } a4 cis'8 d' |
  << { e'2--^\markup\italic "dol." fis'4--^\markup\italic "Cresc." g'-- |
       e'4-- fis'4-- b4-- e'4-- |
       d'2--^\markup\bold "rall." cis'2-- } \\
     { r8 b8 g b~ b b e' b~ | b8 s8 b8 s8 s2 | s1 } >> |
  \tempo "a Tempo"
  d'2~ d'8. fis'16 a'( d'' fis'' a'') |
  \grace { b'16 eis'' } b''2.(\< cis'''4\! |
  fis'''4.\sf d'''8 a''\> fis'' d'' a'\!) |
  g'4(\p\< bes'2\> cis'4)\!~ |
  cis'8^\markup\italic "dol." \tuplet 3/2 { cis'16( d' e' } d'2) fis'4( |
  a'4 d'' fis'' a'') |
  << { a'''1~ | a'''2 d'2( | e'4.\< fis'8 fis'2~\sf | fis'2 e'2)^\markup\italic "dim." }
     \\ { s1 | d''8 fis'' a'' r8 s2 | cis'1\sf | cis'1\p } >> |
  \tempo "calmato"
  d'2. \tuplet 3/2 { cis'8( d' e' } |
  d'2.) \tuplet 3/2 { cis'8( d' e' } |
  d'1) |
  d'1\fermata\pp \bar "|."
}
lhI = {
  << { fis,8 dis fis b fis b dis' fis' } \\ { <fis,, fis,>1\arpeggio-> } >> |
  << { e,8 b, e g b g' e' b } \\ { <e,, e,>1\arpeggio } >> |
  << { a,,8 a, d fis a, d fis a } \\ { a,,2 a,2 } >> |
  << { s1 | s8 g s8 g~ g e g b } \\ { a,1~ | a,4 a,2. } \\ { a,,1~ | a,,1 } >> |
  << { b8 g e b~ b b a g } \\ { <a,, a,>1\arpeggio_\markup\italic "dim." } >> |
  << { r8 a, d fis a fis d a, } \\ { <d,, d, fis>1\arpeggio } >> |
  << { cis,8 gis, b, eis gis b eis' gis } \\ { cis,1 } >> |
  << { d,8 a, d fis a d' a fis } \\ { d,1 } >> |
  << { es,8 bes, cis g bes g bes, g } \\ { es,1 } >> |
  << { d,8 a, d fis a fis d a, } \\ { d,1 } >> |
  << { d,8 a, d fis a fis d a, } \\ { d,1 } >> |
  << { d,8 a, d fis a d' fis' a' } \\ { d,1 } >> |
  r2 <b,, b, d fis>2\arpeggio |
  <ais,, ais, fis>1\arpeggio |
  <a,, a, g>1\arpeggio |
  << { fis2. s4 } \\ { d,8 a, d fis a4 r4 } \\ { d,1 } >> |
  << { fis2. s4 } \\ { d,8 a, d fis a4 r4 } \\ { d,1 } >> |
  << { fis2 fis2 } \\ { <d, a,>2 <d, a,>2 } >> |
  <d, a, d fis>1\arpeggio\fermata |
}

\score {
  \new PianoStaff <<
    \new Staff = "up" {
      \clef treble \key d \major \time 4/4
      \rhA \rhB \rhC \rhD \rhE \rhF \rhG \rhH \rhI
    }
    \new Staff = "down" {
      \clef bass \key d \major \time 4/4
      \lhA \lhC \lhD \lhE \lhF \lhG \lhH \lhI
    }
  >>
  \layout { }
  \midi { \tempo 4 = 54 }
}
