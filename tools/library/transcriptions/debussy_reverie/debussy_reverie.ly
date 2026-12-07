\version "2.24.0"
%% Claude Debussy, Rêverie (L. 68), 1890
%% Transcribed for Moonlight by hand from the page images of two editions, then checked bar by bar
%% against two OMR readings (Audiveris) of the same editions:
%%   - Paris: E. Fromont, 1905, plate E. 1403 F. (public domain; IMSLP #917267)
%%   - Xinhao Zheng, typeset 2024 (CC BY-SA 4.0; IMSLP #931482)
%% Where the editions differ, the Fromont edition is followed (bar 75 in 3/4).
%% This transcription is licensed CC BY-SA 4.0 (ShareAlike, as the Zheng edition it draws on).
\header {
  title = "Rêverie" composer = "Claude Debussy"
  source = "E. Fromont, Paris 1905 (IMSLP #917267) and X. Zheng 2024 typeset (IMSLP #931482)"
  license = "CC BY-SA 4.0"
  maintainer = "Moonlight (hand transcription, cross-checked with Audiveris OMR of both editions)"
}
%% bars 1-24 (Zheng 2024 / Fromont 1905)
rhA = {
  \oneVoice
  R1*2 |
  g''2( d''2~ | d''4 e''8 f'' g''4 e''8 d'') |
  \tuplet 3/2 { e''4( c'' e'' } d''2)~ | d''2 bes'4( d'' | e'' f'' c''2~ | c''2 g'2) |
  \voiceOne a'1~( | a'1) | \oneVoice
  a''2(\p_\markup { \italic "meno" } e''2~ | e''4 c''8 e'' d''4 bes'8 g') |
  a''2(\mf e''2~ | e''4 c''8 e'' d''4 bes'8 g') |
  g''2(_\markup { \italic "dim." } d''2~ | d''4 bes'8 d'' c''4 a'8 g' |
  \voiceOne a'4 e'8 a' f'4 d'8 f' | \oneVoice d'2 c'2) |
  \voiceOne <c'' c'''>2( <g' g''>2~ | <g' g''>4 <a' a''>8 <bes' bes''> <c'' c'''>4 <a' a''>8 <g' g''>) |
  \tuplet 3/2 { <a' a''>4( <f' f''> <a' a''>) } <g' es'' g''>2~( | \oneVoice <g' es'' g''>2 <es' c'' es''>4 <g' g''> |
  \voiceOne <a' a''>4 <bes' bes''> <f' d'' f''>2~ | <f' d'' f''>2) <a' a''>4( <bes' bes''> |
}
rhB = {
  s1*8 |
  r4 a8( f' d' a c' f') | r4 a8( f' d' a c' f') |
  s1*6 |
  r4 c'4 r4 a4 | s1 |
  es''1\pp | es''2 es''2 | es''2 s2 | s1_\markup { \italic "poco cresc." } | d''2 s2 | s2 d''2 |
}
lhA = {
  \voiceOne bes8(^\pp c' d' g'~ g' d' c' bes~) | bes( c' d' g'~ g' d' c' bes~) | bes( c' d' g'~ g' d' c' bes~) |
  \oneVoice bes8( c' d' g'~ g' d' c' bes~) | bes( c' d' g'~ g' d' c' bes~) | bes( c' d' g'~ g' d' c' bes) |
  a( bes c' f'~ f' c' bes a) | g( a bes e'~ e' bes a g) |
  \clef bass \voiceOne f,8 c~ c2. | f,8 c~ c2. | \oneVoice
  d,8( a, d f a c' e' c') | a( f a c') g,( d g bes) |
  d,8( a, d f a c' e' c') | a( f a c') g,( d g bes) |
  c,8( g, e g bes d' e' d') | bes( d' bes g) f,( c f a) |
  a,8( e a e d a f d) | g,( f g <g bes>) c,( g, e <g bes>) |
  f,,8( f, c es g a c' es') | g'( es' c' a g es c f,) |
  f,,8( f, c es g a c' es') | g'( es' c' a g es c f,) |
  bes,,8( f, bes, d f bes d' f') | d'( bes f d bes, f, bes,, f,) |
}
lhB = {
  bes1~ | bes1~ | bes1 | s1*5 | f,1 | f,1 | s1*14 |
}

%% bars 25-50
rhAb = {
  \voiceOne <c'' c'''>4 <d'' d'''>4 <a' d'' a''>2~ | <a' d'' a''>2 <bes' bes''>4 <d'' d'''>4) |
  \oneVoice <f'' cis''' f'''>2(\f <cis'' cis'''>2) | \voiceOne r4 d''8(\p e'' f''4 f''8 a'') |
  \oneVoice <f'' cis''' f'''>2(\f <cis'' cis'''>2) | \voiceOne r4 d''8(\p e'' f''4 f''8 a'' |
  f''4) \oneVoice d'8(_\markup { \italic "dim." } e' f'4 f'8 a' | f'2 d'2~ | <b d'>4 c'4 c''2) |
  c''8( e'' g'' c''' g'' e'' c'' g') |
  \voiceOne es''8(\pp_\markup { \italic "espressivo" } c'' g' c'') es''( c'' g' c'') |
  es''8( c'' g' c'') es''( c'' g' c'') |
  a''8( fis'' d'' fis'') a''( fis'' d'' fis'') | a''8( fis'' d'' fis'') d''( a' fis' a') |
  es''8(\pp c'' g' c'') es''( c'' g' c'') | es''8(\< c'' g' c'') g''( es'' c'' es''\!) |
  gis''8(\sf\> e'' c'' e'') gis''( e'' c'' e'') | gis''8( e'' c'' e'') gis''( c'' gis'' e''\!) |
  \oneVoice a''8(\mf c'' a' c'') a''( c'' a' c'') | a''8( c'' a' c'') a''( c'' a' c'') |
  b''8(_\markup { \italic "dim." } f'' b' f'') \voiceOne c'''8( bes'' f'' bes'') | c'''8( bes'' f'' bes'') c'''( bes'' e'' bes'') |
  \oneVoice c'''8(\p^\markup { \bold "rit." } a'' c'' g'') d'''( a'' d'' bes'' | d''8 a' d' bes') a4 g4 |
  f2 f'2~ | f'2 a'2 |
}
rhBb = {
  f''1_\markup { \italic "più cresc." } | r2 d''2 | s1 | r4 a'2. | s1 | r4 a'2.~ | a'4 s2. | s1*3 |
  <es' g'>4 r <es' g'>4 r | <es' g'>4 r <es' g'>4 r | <a' d''>1~ | <a' d''>1 |
  <es' g'>4 r <es' g'>4 r | <es' g'>4 r <g' c''>4 r | <gis' c''>1~ | <gis' c''>1 |
  s1*2 | s2 c''2~ | c''1 | s1*4 |
}
lhAb = {
  bes,,8( f, bes, d f bes d' f') | d'( bes f d bes, f, bes,, f,) |
  g,,8( g, cis f a cis' f' a') | g,( d f a d' a f d) |
  g,,8( g, cis f a cis' f' a') | g,( d f a d' a f d) | g,( d f a d' a f d) |
  g,( d f a b a g f) | c,8( g, c e g c' e' g') | R1 |
  c'4( bes8 a g2~ | g4 a8 bes c'4 c'8 es') |
  \voiceOne <d' fis'>1 | s1 |
  \oneVoice c'4( bes8 a g2~ | g4 a8 bes c'4 c'8 es') |
  e'1~( | e'2 dis'4 e'4) |
  \clef treble \voiceOne g'4( f'8 e' d'2~ | d'2 e'4 f') |
  f'4( e'8 d' c'2~ | c'2 d'4 e') | \clef bass
  e'4( d'8 c') bes2~ | bes2 c,8( c bes e') |
  \oneVoice f,,8( f, c a~ a4) r4 | R1 | \clef treble
}
lhBb = {
  s1*12 | r4 a4-.( d-. a,-. | d,2-. d,,2-.) | s1*4 |
  <a c'>1~ | <a c'>1 | <gis b>2 <g bes>2~ | <g bes>1 |
  <g bes>2 <g, d>2~\arpeggio | <g, d>2 r2 | s1*2 |
}

%% bars 51-68
rhAc = {
  \oneVoice <d'' f''>4-.(\p^\markup { \bold "a Tempo" } <b' e''>-. <b' e''>-. <d'' f''>-. | <d'' f''>-. <b' e''>-. <b' e''>2-.) |
  \voiceOne <d' f'>4_\markup { \italic "più" \dynamic "p" } <b e'>4 <b e'>4 \tuplet 3/2 { f'8\> a' f'\! } | \oneVoice <b e'>4 <bes d'>4 c'2 |
  \voiceOne <d'' f''>4(\p <b' e''> <b' e''> \tuplet 3/2 { f''8 g'' a'' } | \tuplet 3/2 { f''8 a'' f'' } e''4 e''2) |
  e'4_\markup { \italic "più" \dynamic "p" } \oneVoice <a cis'>4( <ais cis'>4 <b e'>4 | <cis' fis'>4 <dis' gis'>4 <b e'>2) | \bar "||"
  \key e \major
  <a' cis'' fis''>4(\pp <b' dis'' gis''> <gis' b' e''> <e'' gis'' cis'''> |
  <a' cis'' fis''>4 \tuplet 3/2 { <b' dis'' gis''>8 fis'' gis'' } <gis' b' e''>4 <e' gis' b'>4) |
  <dis' e' gis'>4( <cis' e' b'>4 <b e' gis'>4 <gis cis' e'>4 | <a dis' fis'>2) <dis' a' cis''>2( |
  <cis'' fis''>4 <dis'' gis''>4 <b' e''>4 <e'' cis'''>4 | \voiceOne fis''4 \tuplet 3/2 { gis''8 fis'' gis'' } e''4 b''4) |
  cis'''4( e''' dis''' b'' | cis''' e''' fis''' b'') |
  cis'''4(\mf e''' dis''' b'' | cis''' e''' fis''' b'') |
}
rhBc = {
  s1*2 | s2. d'4 | s1 | s2. d''4 | d''4 b'4 b'2 | s1*7 |
  cis''4 dis'' b' e'' | e''2 fis''2 | g''2_\markup { \italic "cresc." } fis''2 | e''2 fis''2 | g''2 fis''2 |
}
rhCc = {
  s1*5 | s2 r4 b4~ | \voiceTwo b4 s2. | s1*11 |
}
lhAc = {
  \oneVoice <d' a'>4-.( <e' gis'>-. <e' gis'>-. <d' a'>-. | <d' a'>-. <e' gis'>-. <e' gis'>2-.) |
  \clef bass <d a>4 <e gis> <e gis> <d a> | \voiceOne f4 e4 <f a>2 |
  \clef treble \oneVoice <d' a'>4( <e' gis'> <e' gis'> <d' a'> | <d' a'> <e' gis'> <e' gis'>2) | \clef bass
  \voiceOne gis4( fis g gis | a b gis2) |
  \key e \major \oneVoice b,,4( b,2 b4~ | b4 b,2 b4~ | b4) b,2( b4~ | b4 b,2 fis4) | \clef treble
  \voiceOne a'4( b' gis' b' | a' b' gis' b') |
  b'1 | b'1 | b'1 | b'1 |
}
lhBc = {
  s1*3 | g,4 c,4 f,4 f,,4 | s1*2 | b,1~ | b,2. e,4 | s1*4 |
  b1 | b2. gis'4 |
  g'2( fis' | e' dis') | g'4( \tuplet 3/2 { a'8 g' a' } fis'2 | e'4 \tuplet 3/2 { fis'8 e' fis' } dis'2) |
}

%% bars 69-101
rhAd = {
  \key c \major \voiceOne
  \tuplet 3/2 { g'''8(\p g'' g''' } \tuplet 3/2 { g'' g''' g'' } \tuplet 3/2 { g''' g'' g''' } \tuplet 3/2 { g'' g''' g'') } |
  \tuplet 3/2 { g'''8( g'' g''' } \tuplet 3/2 { g'' g''' g'' } \tuplet 3/2 { g''' g'' g''' } \tuplet 3/2 { g'' g''' g'') } |
  \oneVoice <a d'>4(_\markup { \italic "più" \dynamic "p" } <b e'>4 \voiceOne c'4 a'4 |
  d'4) \tuplet 3/2 { e'8( d' e' } c'2) |
  d''4 \tuplet 3/2 { e''8( d'' e'' } c''2) |
  \oneVoice \tuplet 3/2 { c''8(\pp e'' g'' } \tuplet 3/2 { bes'' c''' e''' } \tuplet 3/2 { g''' e''' c''' } \tuplet 3/2 { bes'' g'' e'' } |
  \time 3/4 c''8 bes' g' e') s4 | \bar "||"
  \time 2/2 \key f \major
  g''2( g'''8 d''' c''' bes'' | r4 e''8 f'' g''' d''' c''' bes'' |
  \tuplet 3/2 { e''4 c'' e'' } g'''8 d''' c''' bes'' | s2 g'''8 d''' c''' bes'' |
  e''4 f''4 f'''8 c''' bes'' a'' | s2 e'''8 bes'' a'' g'') |
  \voiceOne a'1~( | a'1) |
  \oneVoice a''2(_\markup { \italic "meno" \dynamic "p" } e''2~ | e''4 c''8\< e'' d''4 bes'8 g'\!) |
  a''2(\p e''2~ | e''4 c''8\< e'' d''4 bes'8 g'\!) |
  g''2(\p d''2~ | d''4 bes'8 d'' c''4 a'8 f' |
  g''2 d''2~ | d''4 bes'8 d'' \voiceOne <g' c''>4\> <fis' d''>4\!) |
  \oneVoice <d' g' bes'>4(\p^\markup { \bold "Un peu retenu" } <cis' e' a'> <cis' e' a'> <d' g' bes'> |
  <d' g' bes'> <cis' e' a'> <cis' e' a'>2) |
  \voiceOne bes'4( a' a' \tuplet 3/2 { bes'8 d'' bes' } | a'4 g' f'2) |
  \oneVoice <g'' bes''>4(_\markup { \italic "più" \dynamic "p" } <e'' a''> <e'' a''> <g'' bes''> | <g'' bes''> <e'' a''> <e'' a''>2) |
  \voiceOne bes''4(\pp^\markup { \bold "Rit." \italic "e perdendosi" } a'' a'' \tuplet 3/2 { bes''8 d''' bes'' } | a''2 g''2) |
  \oneVoice <a'' f''' a'''>1 | <a' c'' a''>1\fermata \bar "|."
}
rhBd = {
  f'''2 e'''2 | f'''2 e'''2 | s2 c'2 | a2 bes2 | a'4 b'4 bes'2 | s1 | s2. | s1*6 |
  r4 a8( f' d' a c' f') | r4 a8( f' d' a c' f') | s1*7 | s2 c'2 | s1*2 |
  g'4 e' e' g' | e'2 <d' f'>2 | s1*2 | g''4 e'' e'' g'' | e''1 | s1*2 |
}
rhCd = { s1*4 | s2. \tuplet 3/2 { e'8 g' b' } | s1 | s2. | s1*26 | }
lhAd = {
  \key c \major \voiceOne <f' b'>2( <e' c''>2) | <f' b'>2( <e' c''>2) |
  \clef bass \tuplet 3/2 { f8( g f } \tuplet 3/2 { g f g } \tuplet 3/2 { e g e } \tuplet 3/2 { g e g) } |
  \tuplet 3/2 { f8( g f } \tuplet 3/2 { g f g) } \oneVoice \tuplet 3/2 { c,8( g, e } \tuplet 3/2 { g bes c') } | \clef treble
  \voiceOne \tuplet 3/2 { f'8( g' f' } \tuplet 3/2 { g' f' g') } \clef bass \oneVoice \tuplet 3/2 { c8( g c') } r4 |
  R1 | \time 3/4 s4 s4 c'8 b | \clef treble
  \time 2/2 \key f \major
  \voiceOne s2 d''2~ | d''2 g''4 e''8 d'' | s2 d''2~ | d''2 bes'4 d'' | s2 c''2~ | c''2 g'2 | \clef bass
  f,8 c~ c2. | f,8 c~ c2. | \oneVoice
  d,8( a, d f a c' e' c') | a( f a c') g,( d g bes) |
  d,8( a, d f a c' e' c') | a( f a c') g,( d g bes) |
  es,8( bes, es g bes es' g' es') | bes( g es bes,) es,( c f a) |
  es,8( bes, es g bes es' g' es') | bes( g es bes,) a,( es a, d,) |
  g,,1-> | g,1 |
  \voiceOne d'4( cis' cis' d' | <a cis'>2) r4 \clef treble \oneVoice a'4 |
  d''4( cis'' cis'' d'' | \voiceOne d'' cis'' cis''2) |
  d''4( cis'' cis'' d'' | bes'1) | \clef bass \oneVoice
  f,,8( f, c f a8 c'4 f'8~ | f'1)\fermata |
}
lhBd = {
  d'4( e' c' a') | d'4 \tuplet 3/2 { e'8 d' e' } c'4 a | g,1 | g,2 s2 | g2 s2 | s1 | s2. |
  bes8( c' d' g') s2 | bes8( c' d' g') s2 | bes8( c' d' g') s2 | bes8( c' d' g') s2 |
  a8( bes c' f') s2 | g8( a bes e') s2 | f,1 | f,1 | s1*10 |
  g1 | s2 <d a>2 | s1 | g'2. f'4 | e'2. d'4 | c'1 | s1*2 |
}

\score {
  \new PianoStaff <<
    \new Staff = "up" <<
      \clef treble \key f \major \time 2/2
      \new Voice = "ra" { \tempo \markup { "Andantino" \normal-text \italic "sans lenteur" } \rhA \rhAb \rhAc \rhAd }
      \new Voice = "rc" { \voiceFour s1*50 \rhCc \rhCd }
      \new Voice = "rb" { \voiceTwo \rhB \rhBb \rhBc \rhBd }
    >>
    \new Staff = "down" <<
      \clef treble \key f \major \time 2/2
      \new Voice = "la" { \lhA \lhAb \lhAc \lhAd }
      \new Voice = "lb" { \voiceTwo \lhB \lhBb \lhBc \lhBd }
    >>
  >>
  \layout { }
  \midi { \tempo 2 = 54 }
}
