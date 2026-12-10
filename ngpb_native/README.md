# Native NextGenPB (`ngpb`) for MCCE4, without Apptainer

MCCE4's default PB solver NGPB used to run from an Apptainer image
(`NextGenPB_v1.0.0.sif`). That does not work in an unprivileged Docker container
(e.g. on clusters where `--privileged` is not allowed). This directory builds `ngpb`
natively instead; MCCE4 (`bin/step3.py`, `bin/pbs_interfaces.py`) now calls the
`ngpb` executable directly, with no Apptainer fallback.

Behaviour is unchanged: each NGPB call is a single-process, single-thread `ngpb`
(no `mpirun`); step3 runs `-p N` of them in parallel through `multiprocessing.Pool`.

## Contents

| Path | What |
|---|---|
| `build_ngpb.sh` | Builds and installs `ngpb` on Ubuntu 24.04 (default `PREFIX=/opt/ngpb`) |
| `third_party/` | Upstream source archives of NanoShaper, LIS, octave_file_io, bimpp and NextGenPB, with `SHA256SUMS` (see `third_party/README.md`) |
| `test/Dockerfile.ngpb`, `test/Dockerfile.mcce4` | Test images: Ubuntu 24.04 + ngpb, then + MCCE4 + a Python venv with numpy only (`MCCE_bin/make_venv.sh`). No Apptainer, no conda. |
| `test/run_validation.sh`, `test/compare_validation.py` | Validation run inside the test container and comparison with the reference |
| `validation/` | Reference notes (`reference/REFERENCE.md`, inspection of the official `.sif`, reference scripts) and the build/validation logs of the validated build |

## Build

```bash
sudo bash ngpb_native/build_ngpb.sh                  # all stages -> /opt/ngpb/bin/ngpb
sudo PREFIX=$HOME/ngpb bash ngpb_native/build_ngpb.sh
export PATH=/opt/ngpb/bin:$PATH                      # or: export NGPB_EXE=/opt/ngpb/bin/ngpb
```

Stages: `deps nanoshaper lis octave_file_io bimpp ngpb check` (or `all`), plus `clean`.
Only `deps` (apt-get, needs root) uses the network; the source archives come from
`third_party/` and are checked against `SHA256SUMS`. Set `OFFLINE=1` to forbid any
source download. The result is dynamically linked against the apt libraries
(OpenMPI 4.1, MUMPS, p4est, octave 8.4, OpenBLAS) and finds the rest through RPATH,
so `$PREFIX/bin/ngpb` runs without `LD_LIBRARY_PATH`. `$PREFIX/share/ngpb/BUILD_INFO`
records the versions.

Versions match the official `NextGenPB_v1.0.0.sif`: NextGenPB tag `NextGenPB_v1.0.0`
(commit `00c5e01`), NanoShaper commit `845dd022`, LIS 2.1.6, octave_file_io 1.0.91,
bimpp `NextGenPB-v0.0.01`. Compiler flags are `-O2 -mtune=generic`.

## Test in Docker (unprivileged)

From the repository root:

```bash
docker build -f ngpb_native/test/Dockerfile.ngpb  -t mcce4-port/ngpb:dev  .
docker build -f ngpb_native/test/Dockerfile.mcce4 -t mcce4-port/mcce4:min .
docker run --rm -it --user "$(id -u):$(id -g)" -v "$PWD/runs:/runs" -w /runs mcce4-port/mcce4:min bash
```

`test/run_validation.sh` needs a reference directory produced with the official `.sif`
and unmodified MCCE4 (not included here, ~26 MB; see `validation/reference/REFERENCE.md`
and `validation/reference/scripts/`, where `$WORK` is the project directory and
`$SCRATCH` a scratch disk). Because step2 is stochastic and step4 uses a random
Monte Carlo seed by default, the comparison reuses the reference step1/step2 outputs,
reruns step3 with native ngpb, and runs step4 with a fixed `MONTE_SEED`.

## Validation result (2026-12-10)

Unprivileged Docker container, no Apptainer, `step3.py -s ngpb -p 4`, lysozyme 4lzt:

| Check | Result |
|---|---|
| Standalone ngpb, `ngpb_test/1CCM.pqr` vs official `.sif` | max relative difference 3.3e-11 |
| `head3.lst` epol / dsolv | 273/273 conformers identical |
| `energies/` | 546/546 files byte-identical |
| `pK.out` (same `MONTE_SEED`) | byte-identical |
| Parallelism | at most 4 `ngpb` processes, never `mpirun` |
| Run as uid 1000 and as root | both pass |
| `ngpb` missing | step3 stops in 0.1 s with a clear message |

Logs: `validation/logs/run_validation-uid1000.log`, `validation/logs/validation-root.log`.
The same validation passes again with the image built from the vendored sources only
(`validation/logs/build-ngpb-4-vendored.log`, all source stages with `--network=none`;
`validation/logs/validation-vendored.log`).
`validation/logs/smoke-d8de1ec.log` is an earlier run with a wrong NanoShaper commit
(kept for the record; it is why NanoShaper is pinned to `845dd022`).

### Minimal Python environment (branch `native-ngpb-min`)

The same validation with the conda env replaced by a venv holding only numpy
(pip numpy 2.5.5, Python 3.12.3, image 4.2 GB instead of 9.9 GB) gives identical results:
1CCM max relative difference 3.3e-11, `head3.lst` 273/273 identical, `energies/` 546/546
byte-identical, `pK.out` byte-identical, at most 4 `ngpb` and no `mpirun`, no conda in
the container (`validation/logs/validation-min.log`, `validation/logs/build-mcce4-min.log`).
`setup.sh` and `MCCE_bin/quick_install.sh` were run as a normal user on fresh clones:
both create `<clone>/.venv` with numpy only and put it first on PATH.
