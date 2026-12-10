#!/bin/bash
# Reference MCCE4 step1-4 run on 4lzt with unmodified MCCE4 (dfb53c4) + official NextGenPB.sif.
export APPTAINER_CACHEDIR=$SCRATCH/tmp/apptainer-cache
export APPTAINER_TMPDIR=$SCRATCH/tmp/apptainer-tmp
MC=$WORK/ref/MCCE4-Alpha
ENV=$SCRATCH/conda-envs/mc4-ref
W=${W:-$WORK/reference/4lzt}
T=$SCRATCH/tmp/mcce4-ngpb-tmp      # chmod 1777

export PATH="$MC/bin:$MC/MCCE_bin:$ENV/bin:$PATH"

mkdir -p "$W"; cd "$W" || exit 1
cp "$MC/param_PARSE/calibration_ligand_detect/pka_set/4lzt.pdb" .

{
  echo "date: $(date -Is)"; echo "host: $(hostname)  nproc: $(nproc)"
  echo "python: $(command -v python) $(python --version 2>&1)"
  echo "step3.py: $(command -v step3.py)"
  echo "NextGenPB_MCCE4.sif: $(command -v NextGenPB_MCCE4.sif) -> $(readlink -f "$(command -v NextGenPB_MCCE4.sif)")"
  echo "apptainer: $(command -v apptainer) $(apptainer --version)"
  echo "MCCE4 commit: $(git -C "$MC" rev-parse HEAD)"
  echo "cmd: run_mcce4 4lzt.pdb -d 4 -s ngpb -p 4 -tmp $T"
} > run_env.txt

# ps sampler: every 10 s, record ngpb / mpirun / apptainer processes
sampler() {
  while kill -0 "$1" 2>/dev/null; do
    ts=$(date +%T)
    lines=$(ps -eo pid,ppid,pcpu,etime,rss,args --no-headers | grep -E "[n]gpb --potfile|[m]pirun|[a]pptainer|[s]tarter")
    n=$(ps -eo args --no-headers | grep -c "^ngpb --potfile")
    echo "=== $ts ngpb_procs=$n"
    [ -n "$lines" ] && echo "$lines"
    sleep 10
  done
}

TIMEFORMAT="TOTAL wall=%R s user=%U s sys=%S s"
( time run_mcce4 4lzt.pdb -d 4 -s ngpb -p 4 -tmp "$T" ) > run_mcce4.out 2>&1 &
RUNPID=$!
sampler $RUNPID > ps_samples.log 2>&1 &
wait $RUNPID
echo "run_mcce4 exit=$?" >> run_mcce4.out
wait
