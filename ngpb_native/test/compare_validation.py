#!/usr/bin/env python3
"""Compare native-ngpb validation outputs with the official-.sif reference.

usage: compare_validation.py REF_DIR OUT_DIR
  REF_DIR: reference/ (ngpb_1CCM/direct, 4lzt, 4lzt_seeded)
  OUT_DIR: output of run_validation.sh (ngpb_1CCM, 4lzt_native)
Acceptance (plan): standalone ngpb energies |rel diff| <= 1e-4; pKa |diff| <= 0.1.
"""
import re
import sys
from pathlib import Path

REL_TOL = 1e-4
PKA_TOL = 0.1
results = []


def verdict(name, ok, detail):
    results.append((name, ok))
    print(f"[{'PASS' if ok else 'FAIL'}] {name}: {detail}")


def ngpb_energies(path):
    out = {}
    for line in Path(path).read_text().splitlines():
        m = re.match(r"\s*(Polarization energy|Direct ionic energy|Coulombic energy|"
                     r"Sum of electrostatic energy contributions)\s*\[kT\]:\s*(\S+)", line)
        if m:
            out[m.group(1)] = float(m.group(2))
    return out


def compare_1ccm(ref, out):
    r = ngpb_energies(ref / "ngpb_1CCM/direct/stdout.txt")
    o = ngpb_energies(out / "ngpb_1CCM/stdout.txt")
    if not o:
        verdict("ngpb 1CCM", False, "no energies in native output")
        return
    worst = 0.0
    for k, rv in r.items():
        ov = o.get(k)
        rel = abs(ov - rv) / max(abs(rv), 1e-30) if ov is not None else float("inf")
        worst = max(worst, rel)
        print(f"    {k:45s} ref={rv:.13g}  native={ov!s:22s} rel={rel:.2e}")
    verdict("ngpb 1CCM energies", worst <= REL_TOL, f"max rel diff {worst:.2e} (tol {REL_TOL:g})")


def read_head3(path):
    rows = {}
    for line in Path(path).read_text().splitlines()[1:]:
        f = line.split()
        if len(f) >= 15:
            rows[f[1]] = {"epol": float(f[12]), "dsolv": float(f[13])}
    return rows


def compare_head3(ref, out):
    r = read_head3(ref / "4lzt/head3.lst")
    o = read_head3(out / "4lzt_native/head3.lst")
    same_set = set(r) == set(o)
    verdict("head3.lst conformer set", same_set, f"{len(o)} native vs {len(r)} reference conformers")
    for col in ("epol", "dsolv"):
        diffs = [abs(o[c][col] - r[c][col]) for c in r if c in o]
        mx = max(diffs) if diffs else float("nan")
        n_exact = sum(d == 0 for d in diffs)
        worst = max(((abs(o[c][col] - r[c][col]), c) for c in r if c in o), default=(0, "-"))
        print(f"    {col}: identical {n_exact}/{len(diffs)}, max |diff| {mx:.3f} kcal/mol ({worst[1]})")
    return same_set


def floats(line):
    vals = []
    for tok in line.split():
        try:
            vals.append(float(tok))
        except ValueError:
            pass
    return vals


def compare_energies(ref, out):
    rdir, odir = ref / "4lzt/energies", out / "4lzt_native/energies"
    rfiles = sorted(p.name for p in rdir.iterdir())
    ofiles = sorted(p.name for p in odir.iterdir()) if odir.is_dir() else []
    verdict("energies/ file set", rfiles == ofiles, f"{len(ofiles)} native vs {len(rfiles)} reference files")
    n_ident = n_diff = 0
    max_abs = 0.0
    where = "-"
    for name in rfiles:
        if name not in ofiles:
            continue
        rt, ot = (rdir / name).read_text(), (odir / name).read_text()
        if rt == ot:
            n_ident += 1
            continue
        n_diff += 1
        for rl, ol in zip(rt.splitlines(), ot.splitlines()):
            for a, b in zip(floats(rl), floats(ol)):
                if abs(a - b) > max_abs:
                    max_abs, where = abs(a - b), name
    print(f"    byte-identical files: {n_ident}/{len(rfiles)}; differing: {n_diff}; "
          f"max |diff| of any value {max_abs:.4f} ({where})")


def read_pk(path):
    pk = {}
    for line in Path(path).read_text().splitlines()[1:]:
        f = line.split()
        if len(f) >= 2:
            pk[f[0]] = f[1]
    return pk


def compare_pk(ref, out):
    r = read_pk(ref / "4lzt_seeded/pK.out")
    o = read_pk(out / "4lzt_native/pK.out")
    identical = (ref / "4lzt_seeded/pK.out").read_bytes() == (out / "4lzt_native/pK.out").read_bytes()
    worst, who, mismatch = 0.0, "-", []
    for res, rv in r.items():
        ov = o.get(res)
        try:
            d = abs(float(ov) - float(rv))
            if d > worst:
                worst, who = d, res
        except (TypeError, ValueError):
            if ov != rv:
                mismatch.append(f"{res}: {rv} vs {ov}")
    ok = worst <= PKA_TOL and not mismatch and set(r) == set(o)
    detail = f"byte-identical={identical}, max |dpKa| {worst:.3f} ({who})"
    if mismatch:
        detail += f", non-numeric mismatches: {mismatch}"
    verdict("pK.out vs reference 4lzt_seeded (same MONTE_SEED)", ok, detail)


def main():
    ref, out = Path(sys.argv[1]), Path(sys.argv[2])
    compare_1ccm(ref, out)
    compare_head3(ref, out)
    compare_energies(ref, out)
    compare_pk(ref, out)
    failed = [n for n, ok in results if not ok]
    print("\nOVERALL:", "PASS" if not failed else f"FAIL ({', '.join(failed)})")
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    main()
