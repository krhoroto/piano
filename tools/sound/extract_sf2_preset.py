"""Cut one preset (and only the instruments/samples it uses) out of a SoundFont 2 bank.

Used to ship just the grand piano of GeneralUser GS (S. Christian Collins; licence: free use in
software projects, see tools/sound/GeneralUser-GS-LICENSE.txt) as the iPad's built-in piano sound,
instead of the whole 32 MB General MIDI bank.

usage: extract_sf2_preset.py in.sf2 out.sf2 [bank program]
"""
import struct, sys


def chunks(data, off, end):
    while off < end:
        cid = data[off:off + 4]; size = struct.unpack("<I", data[off + 4:off + 8])[0]
        yield cid, off + 8, size
        off += 8 + size + (size & 1)


def read(path):
    d = open(path, "rb").read()
    assert d[:4] == b"RIFF" and d[8:12] == b"sfbk"
    lists = {}
    for cid, off, size in chunks(d, 12, len(d)):
        if cid == b"LIST":
            kind = d[off:off + 4]
            lists[kind] = {c: d[o:o + s] for c, o, s in chunks(d, off + 4, off + size)}
    return lists


def recs(blob, fmt):
    n = struct.calcsize(fmt)
    return [struct.unpack(fmt, blob[i:i + n]) for i in range(0, len(blob), n)]


PHDR, BAG, MOD, GEN, INST, SHDR = "<20sHHHIII", "<HH", "<HHhHH", "<HH", "<20sH", "<20sIIIIIBbHH"


def main():
    src, dst = sys.argv[1], sys.argv[2]
    bank, prog = (int(sys.argv[3]), int(sys.argv[4])) if len(sys.argv) > 4 else (0, 0)
    L = read(src)
    pd = L[b"pdta"]
    phdr, pbag, pmod, pgen = recs(pd[b"phdr"], PHDR), recs(pd[b"pbag"], BAG), recs(pd[b"pmod"], MOD), recs(pd[b"pgen"], GEN)
    inst, ibag, imod, igen = recs(pd[b"inst"], INST), recs(pd[b"ibag"], BAG), recs(pd[b"imod"], MOD), recs(pd[b"igen"], GEN)
    shdr = recs(pd[b"shdr"], SHDR)
    smpl = L[b"sdta"][b"smpl"]

    pi = next(i for i, p in enumerate(phdr[:-1]) if p[1] == prog and p[2] == bank)
    P = phdr[pi]
    # preset zones
    new_pbag, new_pmod, new_pgen, used_inst = [], [], [], []
    for b in range(P[3], phdr[pi + 1][3]):
        g0, m0 = pbag[b]; g1, m1 = pbag[b + 1]
        new_pbag.append((len(new_pgen), len(new_pmod)))
        new_pmod += pmod[m0:m1]
        for oper, amt in pgen[g0:g1]:
            if oper == 41:
                if amt not in used_inst: used_inst.append(amt)
                amt = used_inst.index(amt)
            new_pgen.append((oper, amt))
    # instruments
    new_inst, new_ibag, new_imod, new_igen, used_s = [], [], [], [], []
    for ii in used_inst:
        new_inst.append((inst[ii][0], len(new_ibag)))
        for b in range(inst[ii][1], inst[ii + 1][1]):
            g0, m0 = ibag[b]; g1, m1 = ibag[b + 1]
            new_ibag.append((len(new_igen), len(new_imod)))
            new_imod += imod[m0:m1]
            for oper, amt in igen[g0:g1]:
                if oper == 53:
                    if amt not in used_s: used_s.append(amt)
                    amt = used_s.index(amt)
                new_igen.append((oper, amt))
    # stereo partners
    for s in list(used_s):
        link = shdr[s][8]
        if shdr[s][9] in (2, 4, 8) and link not in used_s and link < len(shdr) - 1: used_s.append(link)
    # samples: copy each with 46 zero points after it
    out_smpl = bytearray(); new_shdr = []
    for s in used_s:
        name, start, end, ls, le, rate, key, corr, link, typ = shdr[s]
        ns = len(out_smpl) // 2
        out_smpl += smpl[start * 2:end * 2] + b"\0" * 92
        new_shdr.append([name, ns, ns + end - start, ns + ls - start, ns + le - start, rate, key, corr, link, typ])
    for r in new_shdr:
        r[8] = used_s.index(r[8]) if r[8] in used_s else 0
    # terminals
    new_pbag.append((len(new_pgen), len(new_pmod)))
    new_ibag.append((len(new_igen), len(new_imod)))
    def pack(fmt, rows): return b"".join(struct.pack(fmt, *r) for r in rows)
    phdr_out = pack(PHDR, [(P[0], prog, bank, 0, P[4], P[5], P[6]), (b"EOP", 0, 0, len(new_pbag) - 1, 0, 0, 0)])
    inst_out = pack(INST, new_inst + [(b"EOI", len(new_ibag) - 1)])
    shdr_out = pack(SHDR, [tuple(r) for r in new_shdr] + [(b"EOS", 0, 0, 0, 0, 0, 0, 0, 0, 0)])
    pmod_out = pack(MOD, new_pmod + [(0, 0, 0, 0, 0)])
    imod_out = pack(MOD, new_imod + [(0, 0, 0, 0, 0)])
    pgen_out = pack(GEN, new_pgen + [(0, 0)])
    igen_out = pack(GEN, new_igen + [(0, 0)])

    def ck(cid, data): return cid + struct.pack("<I", len(data)) + data + (b"\0" if len(data) & 1 else b"")
    def lst(kind, body): b = kind + body; return b"LIST" + struct.pack("<I", len(b)) + b
    info = L[b"INFO"]
    info_body = b"".join(ck(k, v) for k, v in info.items() if k in (b"ifil", b"isng", b"INAM", b"ICOP", b"IENG"))
    info_body = info_body.replace(b"INAM", b"INAM")
    body = lst(b"INFO", info_body) + lst(b"sdta", ck(b"smpl", bytes(out_smpl))) + \
        lst(b"pdta", ck(b"phdr", phdr_out) + ck(b"pbag", pack(BAG, new_pbag)) + ck(b"pmod", pmod_out) + ck(b"pgen", pgen_out) +
            ck(b"inst", inst_out) + ck(b"ibag", pack(BAG, new_ibag)) + ck(b"imod", imod_out) + ck(b"igen", igen_out) + ck(b"shdr", shdr_out))
    riff = b"RIFF" + struct.pack("<I", len(body) + 4) + b"sfbk" + body
    open(dst, "wb").write(riff)
    print(f"preset {P[0].rstrip(bytes(1)).decode(errors='replace')}: {len(used_inst)} instruments, {len(used_s)} samples, {len(riff) / 1e6:.1f} MB")


if __name__ == "__main__":
    main()
