"""Write sources/patched/<file>.ly = Mutopia source + errata.json corrections (run before parsing/engraving)."""
import json, os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
def main():
    cfg = json.load(open(os.path.join(HERE, "movements.json")))
    errata = json.load(open(os.path.join(HERE, "errata.json")))
    os.makedirs(os.path.join(HERE, "sources/patched"), exist_ok=True)
    for mv in cfg["movements"]:
        src = os.path.join(HERE, mv["ly_original"])
        lines = open(src, encoding="utf-8").read().split("\n")
        for e in sorted(errata.get(mv["id"], []), key=lambda e: (e["line"], e["col"]), reverse=True):
            ln = lines[e["line"] - 1]; c = e["col"] - 1
            if ln[c:c + len(e["from"])] != e["from"]:
                sys.exit(f"errata mismatch {mv['id']} {e}: found {ln[c:c+len(e['from'])]!r}")
            lines[e["line"] - 1] = ln[:c] + e["to"] + ln[c + len(e["from"]):]
        open(os.path.join(HERE, mv["ly"]), "w", encoding="utf-8").write("\n".join(lines))
        print(mv["id"], "errata applied:", len(errata.get(mv["id"], [])))
if __name__ == "__main__":
    main()
