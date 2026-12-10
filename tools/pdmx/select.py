"""Pick PDMX rows (public-domain MuseScore scores) that may be second sources for library pieces.
Usage: select.py PDMX.csv out_dir  -> out_dir/subset.csv (+ prints header and counts)."""
import csv, re, sys, os
csv.field_size_limit(10**9)
PAT = re.compile(r"gymnop|gnossienne|consolation|elise|goldberg|397|happy farmer|landmann|venetian|venezian|gondel|"
                 r"old french|french song|chanson|burgm|arabesque|troldhaugen|wedding day|hochzeitstag|nocturne|"
                 r"rachmanin|rakhmanin|prelude|pr[ée]lude", re.I)
if os.environ.get("PDMX_PATTERN"):
    PAT = re.compile(os.environ["PDMX_PATTERN"], re.I)
src, out = sys.argv[1], sys.argv[2]
os.makedirs(out, exist_ok=True)
with open(src, newline="", encoding="utf-8") as f:
    r = csv.reader(f)
    head = next(r)
    print("HEADER", head)
    rows = [row for row in r if PAT.search(" ".join(row))]
print("matched", len(rows))
with open(os.path.join(out, "subset.csv"), "w", newline="", encoding="utf-8") as g:
    w = csv.writer(g); w.writerow(head); w.writerows(rows)
