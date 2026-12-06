"""Cross-check Mutopia-derived score events against an independent encoding.

Primary   : Mutopia LilyPond (Berners 1908 / Winterberger ed.), CC BY-SA 2.5
Reference : kernScores / craigsapp beethoven-piano-sonatas (Durand 1915 / Dukas ed.)
Reference2: DCML "Annotated Beethoven Sonatas" note tables (CC BY-NC-SA 4.0, build time only)
            A measure is verified when the Mutopia notes equal EITHER reference
            (two independent encodings agree). Where both references agree against
            Mutopia, the Mutopia source is corrected in errata.json (applied before parsing).
            -> different edition AND different encoder, so agreement is genuine
               independent evidence. The kern files carry no explicit licence, so
               they are used ONLY at build time for comparison and are never
               shipped in the app bundle.

Per printed measure we compare multisets of (onset-in-measure, MIDI pitch) for
non-grace, non-tie-continuation notes, and grace pitch multisets separately.
Output: JSON with per-measure status + a human-readable Markdown report.
"""
from __future__ import annotations

import json
import sys
from collections import Counter
from fractions import Fraction as F


def ly_measure_table(interp, measure_len: F):
    partial = interp.partial
    rows = []
    for n in interp.notes:
        if partial:
            if n.onset < partial:
                m, off = 0, n.onset + (measure_len - partial)
            else:
                k = (n.onset - partial) // measure_len
                m, off = int(k) + 1, (n.onset - partial) - k * measure_len
        else:
            k = n.onset // measure_len
            m, off = int(k) + 1, n.onset - k * measure_len
        rows.append((m, off, n))
    return rows


def kern_measure_table(path: str):
    import music21 as m21
    s = m21.converter.parse(path, format="humdrum")
    out = []
    for part in s.parts:
        first_start = {}
        last = None
        for meas in part.getElementsByClass("Measure"):
            start = meas.getOffsetInHierarchy(part)
            num = meas.number
            if num == 0 and last not in (None, 0):
                num = last  # unnumbered continuation (split by repeat barline)
            elif last is not None and num == last:
                pass
            first_start.setdefault(num, start - (meas.paddingLeft or 0))
            last = num
            for n in meas.recurse().notes:
                off = n.getOffsetInHierarchy(part) - first_start[num]
                is_grace = n.duration.isGrace
                tie_cont = n.tie is not None and n.tie.type in ("stop", "continue")
                mnum = num
                if is_grace and off >= meas.barDuration.quarterLength:
                    mnum = num + 1  # grace before next downbeat: same convention as LilyPond
                    off = 0
                for p in n.pitches:
                    out.append((mnum, F(off).limit_denominator(96), p.midi, is_grace, tie_cont))
    return out


def dcml_measure_table(path: str):
    import csv
    out = []
    for r in csv.DictReader(open(path, encoding="utf-8"), delimiter="\t"):
        if r["tied"] in ("-1", "0"):
            continue  # tie continuation
        grace = r["duration_qb"] in ("0", "0.0")
        out.append((int(r["mn"]), F(r["mn_onset"]) * 4, int(r["midi"]), grace))
    return out


def compare(ly_rows, kern_rows, measures, dcml_rows=(), variants=()):
    q = lambda x: F(x).limit_denominator(96)
    res = {}
    for m in measures:
        # sets, not multisets: a unison shared by two voices is one key press
        a = Counter(set((q(off), n.pitch) for mm, off, n in ly_rows if mm == m and not n.grace and "tie_continuation" not in n.artic))
        b = Counter(set((q(off), p) for mm, off, p, g, t in kern_rows if mm == m and not g and not t))
        ga = Counter(n.pitch for mm, off, n in ly_rows if mm == m and n.grace)
        gb = Counter(p for mm, off, p, g, t in kern_rows if mm == m and g)
        # pitch-only comparison helps diagnose rhythm-only differences
        pa = Counter(p for (_, p) in a.elements())
        pb = Counter(p for (_, p) in b.elements())
        c = Counter(set((q(off), p) for mm, off, p, g in dcml_rows if mm == m and not g))
        if a == b and ga == gb:
            status = "match"
        elif dcml_rows and a == c:
            status = "match"          # agrees with the second independent encoding
        elif str(m) in variants:
            status = "edition_variant"  # documented, engraving follows Berners/Winterberger
        else:
            status = "pitch_match_rhythm_diff" if pa == pb and ga == gb else "mismatch"
        diff = None
        if status != "match":
            diff = {
                "only_mutopia": sorted([(str(o), p) for (o, p) in (a - b).elements()])[:12],
                "only_reference": sorted([(str(o), p) for (o, p) in (b - a).elements()])[:12],
                "grace_only_mutopia": sorted((ga - gb).elements()),
                "grace_only_reference": sorted((gb - ga).elements()),
            }
        res[m] = {"status": status, "agrees": ("K" if a == b else "") + ("D" if dcml_rows and a == c else ""),
                  "note": variants.get(str(m)) if status == "edition_variant" else None, "notes_mutopia": sum(a.values()), "notes_reference": sum(b.values()), "diff": diff}
    return res


def main():
    import os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    from ly_parser import parse_file
    cfg = json.load(open(sys.argv[1]))
    errata = json.load(open("errata.json"))
    out_dir = sys.argv[2]
    summary = {}
    md = ["# 월광 소나타 악보 대조 보고서 (자동 생성)", "",
          "- 1차(앱 탑재) 소스: Mutopia #276 LilyPond (Berners 1908 / Winterberger 편집), CC BY-SA 2.5",
          "- 대조 소스 1: kernScores/craigsapp beethoven-piano-sonatas (Durand 1915 / Dukas 편집). 라이선스 표기가 없어 빌드 시 대조에만 사용.",
          "- 대조 소스 2: DCML Annotated Beethoven Sonatas (CC BY-NC-SA 4.0). 빌드 시 대조에만 사용, 앱에 포함하지 않음.",
          "- 비교 단위: 인쇄 마디별 (마디 내 onset, MIDI pitch) 집합. 붙임줄 이어지는 음 제외, 꾸밈음은 음높이만 비교.",
          "- 판정: Mutopia가 두 대조 소스 중 하나와 일치하면 verified. 두 대조 소스가 함께 Mutopia와 다르면 Mutopia를 고침(errata.json, 아래 표).",
          "- 세 판본이 모두 다르게 적은 마디는 edition_variant로 표시하고 Berners/Winterberger 판을 따름.", "",
          "## 고친 곳 (두 대조 소스가 일치)", "", "| 악장 | 마디 | 내용 |", "|---|---|---|"] + [
          f"| {k[-1]} | {e['measure']} | {e['why']} |" for k, v in json.load(open("errata.json")).items() if k.startswith("moonlight") for e in v] + [""]
    for mv in cfg["movements"]:
        interp = parse_file(mv["ly"])
        L = F(mv["measure_len"])
        ly_rows = ly_measure_table(interp, L)
        kern_rows = kern_measure_table(mv["kern"])
        measures = sorted(set(r[0] for r in ly_rows) | set(r[0] for r in kern_rows))
        dcml_rows = dcml_measure_table(mv["dcml"]) if mv.get("dcml") else []
        res = compare(ly_rows, kern_rows, measures, dcml_rows, errata.get("editionVariants", {}).get(mv["id"], {}))
        c = Counter(v["status"] for v in res.values())
        summary[mv["id"]] = {"measures": len(measures), "counts": dict(c), "per_measure": res}
        md.append(f"## {mv['id']} — 마디 {len(measures)}개: " + ", ".join(f"{k} {v}" for k, v in sorted(c.items())))
        md.append("")
        bad = [m for m in measures if res[m]["status"] not in ("match",)]
        if bad:
            md.append("| 마디 | 상태 | Mutopia에만 (onset, pitch) | 대조본에만 | 꾸밈음 차이 |")
            md.append("|---|---|---|---|---|")
            for m in bad:
                d = res[m]["diff"]
                if res[m]["status"] == "edition_variant":
                    md.append(f"| {m} | edition_variant | {res[m]['note']} | | |")
                else:
                    md.append(f"| {m} | {res[m]['status']} | {d['only_mutopia']} | {d['only_reference']} | {d['grace_only_mutopia']} / {d['grace_only_reference']} |")
            md.append("")
    json.dump(summary, open(f"{out_dir}/verification.json", "w"), indent=1, default=str)
    open(f"{out_dir}/VERIFICATION_REPORT.md", "w").write("\n".join(md))
    for k, v in summary.items():
        print(k, v["measures"], v["counts"])


if __name__ == "__main__":
    main()
