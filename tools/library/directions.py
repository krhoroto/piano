"""Every written performance direction in the library, classified into what the playback does with it.

classify(text) -> list of effects (a direction can carry several: "dim. e rit.", "meno mosso. sotto voce").
An empty list means the direction is UNKNOWN: audit_library.py fails the build, so a new piece cannot
ship with a direction that playback silently ignores. Effects:

  ("tempo", bpm)              absolute tempo word (beats per minute of the meter's beat)
  ("rel", factor)             relative change from the tempo in force (meno mosso 0.8, più mosso 1.2 …)
  ("relOrTempo", f, bpm)      relative inside a piece, absolute when it is the opening heading (sostenuto)
  ("tempoI",) ("atempo",)     return to the first tempo / to the tempo before the last change
  ("rit",) ("accel",)         gradual tempo change (shaped by the renderer)
  ("cresc",) ("dim",)         gradual dynamic change
  ("touch", kind)             how the keys are played over a passage: legato, legatissimo, staccato,
                              leggiero, soft, dolce, forza, marcato, canto, espressivo, rubato, steady,
                              trecorde; tenuto and accent act at one instant
  ("meta",)                   no sound of its own: fingering, clefs, section names, fragments of a
                              direction split over two lines (the other half is classified with it)
"""
import re

ABS = [("prestissimo", 200), ("presto", 172), ("vivace", 150), ("allegro", 128), ("allegretto", 108),
       ("moderato", 96), ("andantino", 84), ("andante", 76), ("larghetto", 64), ("adagio", 58),
       ("lento", 52), ("lent", 52), ("largo", 48), ("grave", 44), ("alla marcia", 100), ("not fast", 80),
       ("allegreto", 108), ("menuetto", 120), ("very slow march", 60), ("slow march", 70), ("gaillard", 108)]
ABS.sort(key=lambda w: -len(w[0]))


def _w(word):
    return re.compile(r"(?<![a-zà-ü])" + word + r"(?![a-zà-ü])", re.I)


R = {k: re.compile(v, re.I) for k, v in {
    # gradual tempo
    "rit": r"(?<![a-z])(rit|riten|ritard|rall|rallent|slentando|calando|smorz|morendo|perdendo|allarg|retenu|cédez|cedez)"
           r"|più tranquillo|piu tranquillo",
    "accel": r"(?<![a-z])(accel|stringendo|stretto)|en animant|animé|sempre più mosso|sempre piu mosso",
    "tempoI": r"tempo i\b|tempo primo|\b1o tempo|1[°º] tempo|tempo 1[°º]",
    "alTempo": r"\bal tempo",
    "atempo": r"\ba tempo\b|\bin tempo\b",
    # relative tempo
    "meno": r"meno mosso|un peu moins vite|moins vite",
    "piu": r"più mosso|piu mosso|più animato|piu animato|(?<![a-z])animato|un poco mosso|poco mosso|^mosso",
    "lentoRel": r"più lento|piu lento",
    "calmato": r"calmato",
    "tranq": r"^poco tranquillo",
    "sostenuto": r"^sostenuto",
    "pocoMoto": r"poco moto",
    "agitato": r"agitato",
    # dynamics
    "cresc": r"(?<![a-z])cresc|rinforz",
    "dim": r"(?<![a-z])(dim|decresc|descresc|diminuendo|smorz|calando|morendo|perdendo)",
    # touch
    "legatissimo": r"legatiss",
    "legato": r"(?<![a-z])legato|soutenu",
    "staccato": r"staccato",
    "leggiero": r"leggier|scherz|sur la langue|brillante",
    "soft": r"sotto voce|mezza voce|sempre pianissimo|con sordina|du bout de la pensée|obtenir un creux|très perdu|enfouissez le son|^2 ped\.?$",
    "dolce": r"dolc|^dol\.$",
    "forza": r"con forza|pesante|risoluto|appassionato|con fuoco|il più forte|più forte|piu forte|con brio",
    "canto": r"il canto|il tema|très luisant",
    "marcato": r"marcato|(?<![a-z])marc\.",
    "espressivo": r"espress|expressiv|expressif|cantando|cantabile|con anima|questionnez|postulez|semplice"
                  r"|conseillez-vous|munissez-vous|seul, pendant un instant|portez cela plus loin|ouvrez la tête",
    "rubato": r"rubato|senza tempo",
    "steady": r"pas à pas",
    "trecorde": r"tre corde",
    "tenuto": r"^ten\.?$|^tenuto$",
    "accent": r"^s?f+z?$|^ffz$",
}.items()}

META = re.compile(r"^(\(?[mM]\.[sdg]\.\)?|\d~\d|clefs\..*|coda|trio|repeat 8va|simile|a|poco|molto|sempre|ma sempre|meno"
                  r"|molto e con brio|attacca.*|\(a tempo\)|[lr]\.h\.|\d+|fine|subito)$", re.I)


def classify(text):
    s = re.sub(r"\s+", " ", (text or "").strip().lower())
    if not s:
        return [("meta",)]
    if META.match(s):
        # "(a tempo)" is an editorial reminder: still a return to tempo
        return [("atempo",)] if "tempo" in s and "attacca" not in s else [("meta",)]
    out = []
    has = lambda k: bool(R[k].search(s))
    gradual_tempo = has("rit") or has("accel")
    # gradual first: "poco a poco accelerando … al Tempo I" is reached gradually, not a jump
    if has("accel"): out.append(("accel",))
    if has("rit") and not has("accel"): out.append(("rit",))
    if has("tempoI") and not has("alTempo"): out.append(("tempoI",))
    elif has("atempo"): out.append(("atempo",))
    if has("lentoRel") and not gradual_tempo:
        out.append(("rel", 0.85))
    elif not gradual_tempo:
        for w, bpm in ABS:
            if _w(w).search(s):
                if "con moto" in s or ("mosso" in s and "meno" not in s): bpm *= 1.1
                if "sostenuto" in s or "non troppo" in s or ("assai" in s and bpm < 80): bpm *= 0.93
                if "molto" in s and bpm > 100: bpm *= 1.08
                out.append(("tempo", bpm))
                break
        else:
            small = "poco" in s or "un peu" in s
            if has("meno"): out.append(("rel", 0.9 if "un peu" in s else 0.88 if small else 0.8))
            elif has("piu"): out.append(("rel", 1.15 if s.startswith("mosso") else 1.1 if small else 1.2))
            elif has("tranq"): out.append(("rel", 0.92))
            elif has("calmato"): out.append(("relOrTempo", 0.85, 60))
            elif has("sostenuto"): out.append(("relOrTempo", 0.92, 66))
            elif has("pocoMoto"): out.append(("relOrTempo", 1.08, 108))
            elif has("agitato"): out.append(("rel", 1.1))
    if has("cresc"): out.append(("cresc",))
    if has("dim"): out.append(("dim",))
    for k in ("legatissimo", "staccato", "leggiero", "soft", "dolce", "forza", "canto", "espressivo",
              "rubato", "steady", "trecorde", "tenuto", "accent"):
        if has(k): out.append(("touch", k))
    if has("legato") and not has("legatissimo"): out.append(("touch", "legato"))
    if has("marcato") and not has("canto"): out.append(("touch", "marcato"))
    if has("agitato"): out.append(("touch", "forza"))
    return out


# passage-long touches: which ones replace each other, and how far one reaches when nothing replaces it
FAMILY = {"legato": "art", "legatissimo": "art", "staccato": "art", "leggiero": "art",
          "soft": "weight", "dolce": "weight", "forza": "weight", "marcato": "weight", "trecorde": "weight",
          "canto": "melody", "espressivo": "melody", "rubato": "time", "steady": "time"}
INSTANT = {"tenuto", "accent"}
LOUD = {"f", "ff", "fff", "ffff", "sf", "sfz", "fz"}
QUIET = {"pp", "p", "ppp", "pppp"}


def touch_rows(d):
    """[[t, kind, lenQ]] in performance quarters for the renderer (Expressive.swift applyTouch)."""
    times = d.get("time") or [[0.0, 4, 4]]
    def bar_len(t):
        m = times[0]
        for x in times:
            if x[0] <= t + 1e-9: m = x
        return m[1] * 4.0 / m[2]
    end = max((n[1] + n[3] for n in d.get("perf", [])), default=0.0)
    texts = [(x[0], x[1]) for x in d.get("text", [])] + [(x[0], x[1]) for x in d.get("tempo", []) if x[1]]
    texts.sort(key=lambda x: x[0])
    sections = sorted({t for t, s in texts if any(e[0] in ("tempo", "rel", "relOrTempo", "tempoI") for e in classify(s))}
                      | {x[0] for x in d.get("tempo", []) if x[2]})
    rows = []
    for t, s in texts:
        for e in classify(s):
            if e[0] in ("cresc", "dim"):
                rows.append([t, e[0], round(bar_len(t) * 2, 4)])
            elif e[0] == "touch":
                rows.append([t, e[1], 0.0])
    out = []
    for r in rows:
        t, k = r[0], r[1]
        if k in ("cresc", "dim") or k in INSTANT:
            out.append(r); continue
        fam = FAMILY[k]
        sempre = any(("sempre" in s.lower() and abs(tt - t) < 1e-6) for tt, s in texts)
        cap = t + bar_len(t) * (32 if sempre else 8)
        stop = min([x[0] for x in rows if x[0] > t + 1e-6 and FAMILY.get(x[1]) == fam] + [cap, end])
        stop = min([x for x in sections if x > t + 1e-6] + [stop])
        if k in ("soft", "dolce"):
            stop = min([x[0] for x in d.get("dyn", []) if x[0] > t + 1e-6 and x[1] in LOUD] + [stop])
        if k in ("forza", "marcato"):
            stop = min([x[0] for x in d.get("dyn", []) if x[0] > t + 1e-6 and x[1] in QUIET] + [stop])
        if k == "trecorde":
            continue                                  # only ends a "soft" (una corda) passage: handled as family stop
        out.append([t, k, round(max(0.0, stop - t), 4)])
    out.sort(key=lambda r: (r[0], r[1]))
    return out
