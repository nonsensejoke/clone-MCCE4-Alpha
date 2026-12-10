#!/bin/bash
# Reproducibility protocol for comparing PB solvers:
#  A) 4lzt_s3rerun : take step1/step2 products of reference/4lzt, rerun step3 (-s ngpb -p 4),
#                    then step4 with a fixed MONTE_SEED.
#  B) 4lzt_seeded  : take step1-3 products of reference/4lzt (its energies/ + head3.lst),
#                    rerun only step4 with the same fixed MONTE_SEED.
# reference/4lzt itself is left untouched.
export APPTAINER_CACHEDIR=$SCRATCH/tmp/apptainer-cache
export APPTAINER_TMPDIR=$SCRATCH/tmp/apptainer-tmp
MC=$WORK/ref/MCCE4-Alpha
ENV=$SCRATCH/conda-envs/mc4-ref
R=$WORK/reference
T=$SCRATCH/tmp/mcce4-ngpb-tmp
SEED=${SEED:-20261210}
export PATH="$MC/bin:$MC/MCCE_bin:$ENV/bin:$PATH"
TIMEFORMAT="wall=%R s user=%U s sys=%S s"

STEP4_OUT="--exclude=pK.out --exclude=pK_extended.out --exclude=fort.38 --exclude=sum_crg.out --exclude=entropy.out --exclude=mc_out --exclude=respair.lst"

# A) step1/2 products only
A=$R/4lzt_s3rerun
mkdir -p "$A"
rsync -a --exclude=energies --exclude=head3.lst --exclude=logs --exclude=ps_samples.log \
      --exclude=run_mcce4.out --exclude=progress_step3.log $STEP4_OUT "$R/4lzt/" "$A/"
cd "$A" || exit 1
{ time step3.py -d 4 -s ngpb -p 4 -t "$T" ; } > step3.log 2>&1
echo "step3 exit=$?" >> step3.log
{ time step4.py --xts -u MONTE_SEED=$SEED ; } > step4_seed.log 2>&1
echo "step4 exit=$?" >> step4_seed.log

# B) step1-3 products of the reference run, step4 only
B=$R/4lzt_seeded
mkdir -p "$B"
rsync -a --exclude=logs --exclude=ps_samples.log --exclude=run_mcce4.out $STEP4_OUT "$R/4lzt/" "$B/"
cd "$B" || exit 1
{ time step4.py --xts -u MONTE_SEED=$SEED ; } > step4_seed.log 2>&1
echo "step4 exit=$?" >> step4_seed.log
