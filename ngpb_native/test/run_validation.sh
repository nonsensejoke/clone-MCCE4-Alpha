#!/usr/bin/env bash
# Validation of native ngpb + apptainer-free MCCE4 against the official-.sif reference.
# Runs INSIDE the mcce4-port/mcce4:dev container (unprivileged), e.g.:
#   docker run --rm --user "$(id -u):$(id -g)" \
#     -v "$WORK/reference:/ref:ro" \
#     -v "$WORK/runs:/runs" \
#     -v "$PWD/ngpb_native/test:/test:ro" \
#     mcce4-port/mcce4:dev bash /test/run_validation.sh
# Protocol (see ngpb_native/README.md): step1/step2 products are taken from the
# reference run (step2 is stochastic); step3 is rerun with native ngpb; step4 uses the
# same fixed MONTE_SEED as reference/4lzt_seeded.
set -uo pipefail

REF=/ref
OUT=${OUT:-/runs/validation}
SEED=${SEED:-20261210}
NPROC=${NPROC:-4}
MC=/opt/MCCE4-Alpha
TIMEFORMAT="wall=%R s user=%U s sys=%S s"

mkdir -p "$OUT"
exec > >(tee "$OUT/run_validation.log") 2>&1

echo "== environment"
echo "user: $(id -u):$(id -g)"
echo "apptainer: $(command -v apptainer || echo none)"
echo "singularity: $(command -v singularity || echo none)"
echo "ngpb: $(command -v ngpb)"
echo "conda: $(command -v conda || echo none)"
echo "python: $(command -v python) $(python -c 'import sys, numpy; print(sys.version.split()[0], "numpy", numpy.__version__)' 2>&1)"
cat /opt/ngpb/share/ngpb/BUILD_INFO

count_procs() {  # print counts of ngpb / mpirun / orted processes (no ps in the image)
    local n=0 m=0 o=0 c
    for c in /proc/[0-9]*/comm; do
        case "$(cat "$c" 2>/dev/null)" in
            ngpb) n=$((n+1)) ;; mpirun|mpiexec|orterun) m=$((m+1)) ;; orted) o=$((o+1)) ;;
        esac
    done
    echo "ngpb=$n mpirun=$m orted=$o"
}

# ---------------------------------------------------------------- 1. standalone ngpb
echo; echo "== 1. standalone ngpb on ngpb_test/1CCM.pqr"
D="$OUT/ngpb_1CCM"
rm -rf "$D"; mkdir -p "$D"
cp "$MC/ngpb_test/1CCM.pqr" "$MC/ngpb_test/options.prm" "$D/"
( cd "$D" && { time ngpb --prmfile options.prm > stdout.txt 2> stderr.txt ; } 2> time.txt; echo "exit=$?" > exit.txt )
cat "$D/exit.txt" "$D/time.txt"

# ---------------------------------------------------------------- 2. MCCE4 4lzt, frozen step1/2
echo; echo "== 2. 4lzt: step3 (native ngpb, -p $NPROC) + step4 (MONTE_SEED=$SEED)"
W="$OUT/4lzt_native"
rm -rf "$W"; mkdir -p "$W" "$OUT/ngpb-tmp"
tar -C "$REF/4lzt" \
    --exclude=./energies --exclude=./head3.lst --exclude=./logs --exclude=./ps_samples.log \
    --exclude=./ps_ngpb_summary.txt --exclude=./run_mcce4.out --exclude=./progress_step3.log \
    --exclude=./pK.out --exclude=./pK_extended.out --exclude=./fort.38 --exclude=./sum_crg.out \
    --exclude=./entropy.out --exclude=./mc_out --exclude=./respair.lst --exclude=./run_env.txt \
    -cf - . | tar -C "$W" -xf -
cd "$W" || exit 1

{ time step3.py -d 4 -s ngpb -p "$NPROC" -t "$OUT/ngpb-tmp" > step3.log 2>&1 ; } 2> step3.time &
S3=$!
: > proc_samples.log
while kill -0 "$S3" 2>/dev/null; do
    echo "$(date +%T) $(count_procs)" >> proc_samples.log
    sleep 2
done
wait "$S3"; echo "step3 exit=$?"; cat step3.time
echo "max concurrent: $(awk '{split($2,a,"="); if(a[2]>m)m=a[2]} END{print "ngpb=" m}' proc_samples.log)," \
     "$(grep -c 'mpirun=[1-9]' proc_samples.log) samples with mpirun," \
     "$(wc -l < proc_samples.log) samples total"
[[ -f failed_conformers.txt ]] && { echo "failed_conformers.txt:"; cat failed_conformers.txt; }

{ time step4.py --xts -u MONTE_SEED="$SEED" > step4.log 2>&1 ; } 2> step4.time
echo "step4 exit=$?"; cat step4.time

# ---------------------------------------------------------------- 3. failure path
echo; echo "== 3. step3 with ngpb unavailable (must fail fast with a clear message)"
F="$OUT/4lzt_no_ngpb"
rm -rf "$F"; mkdir -p "$F"
tar -C "$W" --exclude=./energies --exclude=./head3.lst --exclude=./pK.out --exclude=./fort.38 \
    --exclude=./step3.log --exclude=./step4.log -cf - . | tar -C "$F" -xf -
( cd "$F" && { time env PATH="${PATH//\/opt\/ngpb\/bin:/}" NGPB_EXE= step3.py -d 4 -s ngpb -p 2 -t "$OUT/ngpb-tmp" > step3.log 2>&1 ; } 2> step3.time
  echo "exit=$?"; cat step3.time; grep -m3 -iE "ngpb|critical" step3.log )

# ---------------------------------------------------------------- 4. compare
echo; echo "== 4. comparison with reference"
python3 /test/compare_validation.py "$REF" "$OUT"
