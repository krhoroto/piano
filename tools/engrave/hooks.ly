%% Moonlight engraving hooks (LilyPond 2.24). Included into every engraved score at build time.
%%  * tags note heads (class "nh", id "nK", onset/pitch/bar) and markings (class "mk", data-k) in the SVG
%%  * dumps every note and marking with its musical time to a JSON-lines file
%%    (path in the Scheme variable moonlight-dump-path) so the app's playback data comes from
%%    exactly what LilyPond engraved.

#(load (ly:find-file "hooks.scm"))

\layout {
  \context { \Score \consists #moonlight-dump-engraver }
}
