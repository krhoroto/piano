import sys, music21 as m21
def dyn_by_bar(xml):
    s = m21.converter.parse(xml)
    try: s = s.expandRepeats()
    except Exception as e: print("noexpand", e, file=sys.stderr)
    out=[]  # (barIndex, fracInBar, staffIdx, value)
    p0=list(s.parts[0].getElementsByClass('Measure'))
    pickup = 1 if p0 and p0[0].duration.quarterLength < (p0[0].barDuration.quarterLength or 0) - 1e-6 else 0
    for si,p in enumerate(s.parts):
        ms = list(p.getElementsByClass('Measure'))
        for bi,m in enumerate(ms):
            L = m.barDuration.quarterLength or 1
            for d in m.recurse().getElementsByClass('Dynamic'):
                off = d.getOffsetInHierarchy(m)
                out.append((bi, float(off)/L, si, d.value))
    return out, pickup, max(len(list(p.getElementsByClass('Measure'))) for p in s.parts)
if __name__=="__main__":
    o,n=dyn_by_bar(sys.argv[1]); print(n, len(o), o[:12])
