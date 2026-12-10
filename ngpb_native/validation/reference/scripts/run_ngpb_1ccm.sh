#!/bin/bash
# Standalone NextGenPB reference run on MCCE4 ngpb_test/1CCM.pqr using the official sif.
export APPTAINER_CACHEDIR=$SCRATCH/tmp/apptainer-cache
export APPTAINER_TMPDIR=$SCRATCH/tmp/apptainer-tmp
S=$SCRATCH/apptainer-images/NextGenPB_v1.0.0.sif
B=$WORK/reference/ngpb_1CCM
SRC=$WORK/ref/MCCE4-Alpha/ngpb_test
TIMEFORMAT="wall=%R s user=%U s sys=%S s"

run() {
  d=$1; shift
  mkdir -p "$B/$d"; cd "$B/$d" || exit 1
  cp "$SRC/1CCM.pqr" "$SRC/options.prm" .
  echo "$*" > command.txt
  { time "$@" > stdout.txt 2> stderr.txt; echo "exit=$?" >> command.txt; } 2> time.txt
}

# README/tutorial style (single MPI rank)
run mpirun_np1 apptainer exec "$S" mpirun -np 1 ngpb --prmfile options.prm
# Single process without mpirun (how the native build will be used)
run direct apptainer exec "$S" ngpb --prmfile options.prm
