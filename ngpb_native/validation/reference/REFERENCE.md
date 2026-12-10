# MCCE4 + official NextGenPB.sif reference results

Generated 2026-12-10 on a Debian test host (Debian 13, 6 cores, 15 GB, apptainer 1.5.2, unprivileged user).
Purpose: baseline for validating the native (Ubuntu 24.04, dynamic, no-apptainer) ngpb build and the apptainer-free MCCE4.

Everything lives under `$WORK/reference/`:

| path | content |
|---|---|
| `sif_inspect/` | `sha256.txt`, `deffile.def` (full), `environment.txt`, `labels.txt`, `runscript.txt`, `container_probe.txt` (ldd, rpm versions, git commits, `local_settings.mk`) |
| `ngpb_1CCM/` | standalone ngpb runs on `ngpb_test/1CCM.pqr` (`mpirun_np1/`, `direct/`, `direct_rep2/`, `direct_rep3/`), each with `command.txt`, `stdout.txt`, `stderr.txt`, `time.txt`, `exposed.xyz`, `exposedIndices.txt` |
| `4lzt/` | **main reference**: full `run_mcce4` step1–4 run (default, unseeded); `step2_out.pdb`, `head3.lst`, `energies/` (546 files), `pK.out`, `pK_extended.out`, `sum_crg.out`, `fort.38`, `logs/step{1..4}.log`, `run_mcce4.out`, `ps_samples.log`, `ps_ngpb_summary.txt`, `run_env.txt` |
| `4lzt_rep2/` | identical second full run (to measure run-to-run variance) |
| `4lzt_s3rerun/` | step1/2 products copied from `4lzt/`, step3 rerun, then step4 with `MONTE_SEED=20261210` |
| `4lzt_seeded/` | step1–3 products copied from `4lzt/`, step4 only with `MONTE_SEED=20261210` |
| `mc4-ref.conda-list.txt` | `conda list --export` of the env |
| `scripts/` | `run_ngpb_1ccm.sh`, `run_4lzt_ref.sh`, `run_4lzt_frozen.sh` (exact commands used) |

## 1. Official image

- File: `$SCRATCH/apptainer-images/NextGenPB_v1.0.0.sif` (1,627,877,376 bytes)
  from `https://github.com/concept-lab/NextGenPB/releases/download/NextGenPB_v1.0.0/NextGenPB.sif`
- **sha256 `244d573aa46d90b5e8f0f4373afc9d6328fd16d36d1a06fb362a5ba4691cfcfe`**
- Labels: built `Tuesday_24_June_2025_18:20:57_CEST` with apptainer 1.3.4, maintainer vincenzo.diflorio@iit.it, `From: rockylinux:9`

### deffile summary (full text in `sif_inspect/deffile.def`)

- `BootStrap: docker`, `From: rockylinux:9` → **Rocky Linux 9.6**, gcc 11.5.0, glibc 2.34 (not Ubuntu).
- `dnf --enablerepo=crb install` of the toolchain plus distro `MUMPS MUMPS-devel scotch openblas-devel boost tbb CGAL-devel qhull-devel arpack-devel octave octave-devel` etc.
- `CFLAGS=CXXFLAGS=FCFLAGS="-O2 -mtune=generic"`.
- Built from source, in order:
  1. **OpenMPI 4.1.8** → `/opt/openmpi` (`--enable-mpi-fortran=all --disable-mpi-cxx --without-libltdl --disable-dlopen ...`)
  2. **NanoShaper**, `gitlab.iit.it/SDecherchi/nanoshaper` master (unpinned in deffile; image has commit `845dd02249bc12a5d631470f4009ad1f65ae8e95`, 2025-06-13 "updated readme version 0.8"), `CMakeLists_so.txt`, Release, shared lib at `/opt/nanoshaper/build_lib/libNanoShaper.so`
  3. **LIS 2.1.6** → `/opt/lis` (`--enable-mpi --enable-shared --disable-static`)
  4. **p4est 2.8.6** (+ libsc) → `/opt/p4est` (`CC=mpicc --enable-mpi --enable-shared --disable-vtk-binary --without-blas CPPFLAGS=-DSC_LOG_PRIORITY=SC_LP_ESSENTIAL`)
  5. **octave_file_io v1.0.91** → `/opt/octave_file_io` (`CC=mpicc CXX=mpicxx`)
  6. **bimpp tag `NextGenPB-v0.0.01`** → `/opt/bimpp` (`-DOMPI_SKIP_MPICXX -DHAVE_OCTAVE_44 -DBIM_TIMING`, `--with-blas-lapack=-lopenblas`, MUMPS from `/usr/lib64`, extra libs `-lscotch -lmpi -lmpi_usempif08 -lmpi_usempi_ignore_tkr -lmpi_mpifh -lopenblas -lgfortran`)
  7. **NextGenPB**: `git clone --branch main https://github.com/vdiflorio/NextGenPB.git` → `/usr/local/nextgenPB`, `local_setting/local_settings_rocky_fast.mk` with `CXXFLAGS=-O2 -mtune=generic`, `make clean all`.
     Image commit **`00c5e01dc5ffb0c3a3362761fa612aceef986fa8`** (2025-06-24, "fix small bug in focusing energy", `git describe` = `v0.0.1-70-g00c5e01`).
     **This is exactly the concept-lab tag `NextGenPB_v1.0.0`** (`git ls-remote --tags concept-lab/NextGenPB` → `00c5e01… refs/tags/NextGenPB_v1.0.0`), so building from that tag reproduces the same source.
- `%environment`: `PATH=/opt/openmpi/bin:/usr/local/nextgenPB/src:$PATH`, `LD_LIBRARY_PATH=/opt/openmpi/lib:...`, `OMP_NUM_THREADS=1`, `MPIEXEC=mpirun`, `DISPLAY=""`. (Note: **no** `OPENBLAS_NUM_THREADS`.)
- `%runscript`/`%startscript`: empty (commented out).
- ngpb compile flags (`src/local_settings.mk`): `CXX=mpicxx`, `-DHAVE_OCTAVE_44 -DOMPI_SKIP_MPICXX -DBIM_TIMING -DUSE_MPI`, rpaths to `/opt/{nanoshaper/build_lib,bimpp/lib,octave_file_io/lib,lis/lib,p4est/lib}`; `LIBS=-lNanoShaper -lbim -lbimmumps -lbimlis -lbimp4est -lbimlinalg -llis -ldmumps -lmumps_common -lscotcherr -lbz2 -lmpi_usempif08 -lmpi_usempi_ignore_tkr -lmpi_mpifh -lmpi -lp4est -lsc`.

### Dependency versions (from `ldd /usr/local/nextgenPB/src/ngpb` + `rpm -q`, see `container_probe.txt`)

| component | version in official sif | source |
|---|---|---|
| base OS | Rocky Linux 9.6, gcc 11.5.0, glibc 2.34 | docker rockylinux:9 |
| OpenMPI | 4.1.8 | source, `/opt/openmpi` |
| p4est / libsc | 2.8.6 (`libp4est.so.3`, `libsc.so.3`) | source |
| LIS | 2.1.6 (MPI) | source |
| MUMPS | 5.5.1 **sequential** (`libdmumps-5.5.so`, `libmpiseq-5.5.so`) | Rocky RPM |
| octave | 7.3.0 (`liboctinterp.so.10`, `liboctave.so.9`) | Rocky RPM |
| octave_file_io | 1.0.91 | source |
| bimpp | NextGenPB-v0.0.01 | source |
| NanoShaper | gitlab master @ 845dd022 (v0.8) | source |
| OpenBLAS | 0.3.26 (+ flexiblas via octave) | Rocky RPM |
| scotch | 6.1.2 | Rocky RPM |
| boost | 1.75.0 | Rocky RPM |
| TBB | 2020.3 (`libtbb.so.2`) | Rocky RPM |
| CGAL | 5.6.2 (header only) | Rocky RPM |
| arpack / qhull | 3.8.0 / 7.2.1 | Rocky RPM |
| hdf5, GraphicsMagick, fftw3, SuiteSparse, GL/X11, curl… | pulled in transitively by liboctinterp | Rocky RPM |

## 2. Standalone ngpb on `ngpb_test/1CCM.pqr` + `options.prm`

Inputs copied unchanged from `MCCE4-Alpha/ngpb_test/` (642 atoms; mesh_shape 0, scale 2.0, perfil 0.95/0.2, eps 2/80, I=0.145 M, T=298.15, bc_type 1, calc_energy 2, calc_coulombic 1; solver options not set → ngpb defaults: LIS CGS + SSOR, tol 1e-6, double).

Commands (run in a copy directory, `APPTAINER_CACHEDIR/TMPDIR` under `$SCRATCH/tmp`):

```bash
# NextGenPB tutorial style (single MPI rank)
apptainer exec $SCRATCH/apptainer-images/NextGenPB_v1.0.0.sif mpirun -np 1 ngpb --prmfile options.prm
# no mpirun (singleton MPI) — how MCCE4 step3 and the native build call it
apptainer exec $SCRATCH/apptainer-images/NextGenPB_v1.0.0.sif ngpb --prmfile options.prm
```

Both exit 0, stderr empty, 123 LIS iterations, wall ≈ 7.7–7.9 s (user ≈ 7.5 s). Grid: 391,543 nodes / 408,808 quadrants.

| quantity [kT] | `mpirun_np1` | `direct` (= `direct_rep2` = `direct_rep3`, bit-identical) |
|---|---|---|
| Polarization energy | -384.6169807612087 | **-384.6169807614726** |
| Direct ionic energy | -0.2516508588357826 | **-0.2516508588913311** |
| Coulombic energy | -10097.24155852403 | **-10097.24155852403** |
| Sum of electrostatic energy contributions | -10482.11019014407 | **-10482.11019014439** |
| Net charge [e] | 7.327471962526033e-15 | 7.327471962526033e-15 |
| Flux charge [e] | -5.95e-13 | 1.22e-10 |

- Repeated `direct` runs are bit-for-bit identical. `mpirun -np 1` vs no-mpirun differ in the LIS residual history from iteration ~40 on, but the polarization energy agrees to 7e-13 relative. So the official binary's own "noise floor" is ~1e-12, far below the 1e-4 acceptance criterion.
- Cosmetic upstream bug: the System Information block prints the molecular dielectric as `Solvent epsilon : 2`.
- Reference value for the native build: **Polarization energy = -384.6169807614726 kT** (no-mpirun run), accept |Δ|/|E| ≲ 1e-4.

## 3. MCCE4 setup (unmodified)

- Repo: `$WORK/ref/MCCE4-Alpha`, commit **`dfb53c475d3100f7bc8c0ff024c964b0ef502228`** (2026-12-09, "Edit submit_mcce4.sh to use 4G memory"); `git status` clean (the `.sif` links are git-ignored). No source file modified.
- Conda env: `conda env create -p $SCRATCH/conda-envs/mc4-ref -f mc4.yml` with `~/.miniconda3` (conda 26.5.3), `CONDA_PKGS_DIRS=$SCRATCH/tmp/conda-pkgs`; took 6 min 14 s. python 3.10.22, numpy 2.2.6, scipy 1.15.2, openeye-toolkits 2025.2.3, pymol-open-source 3.1.0 (full list: `mc4-ref.conda-list.txt`).
- `.sif` placement as in `setup.sh::setup_ngpb` (download branch), so `shutil.which("NextGenPB_MCCE4.sif")` resolves via `$MC/bin` on PATH:
  ```bash
  chmod +x $SCRATCH/apptainer-images/NextGenPB_v1.0.0.sif
  ln -sf $SCRATCH/apptainer-images/NextGenPB_v1.0.0.sif $MC/bin/NextGenPB.sif
  ln -sf NextGenPB.sif $MC/bin/NextGenPB_MCCE4.sif
  ```
  `setup.sh` itself was **not** run (no apptainer install, no `mcce4-alpha.sif` build).
- Environment for runs: `PATH=$MC/bin:$MC/MCCE_bin:$SCRATCH/conda-envs/mc4-ref/bin:$PATH`, `APPTAINER_CACHEDIR=$SCRATCH/tmp/apptainer-cache`, `APPTAINER_TMPDIR=$SCRATCH/tmp/apptainer-tmp`.
- step3 tmp dir: `$SCRATCH/tmp/mcce4-ngpb-tmp` (mode `1777`). Because it is not under `/tmp`, step3 bind-mounts its **parent** `$SCRATCH/tmp` into the instance (`apptainer instance start --bind $SCRATCH/tmp:$SCRATCH/tmp …`). Per-conformer work dirs are `…/mcce4-ngpb-tmp/pbe_data.<cwd-with-dots>_<confID>/`, deleted after each conformer (no `--debug`).

## 4. Full pipeline on 4lzt (`reference/4lzt/`)

Input: `param_PARSE/calibration_ligand_detect/pka_set/4lzt.pdb` copied into the work dir.

```bash
cd $WORK/reference/4lzt
run_mcce4 4lzt.pdb -d 4 -s ngpb -p 4 -tmp $SCRATCH/tmp/mcce4-ngpb-tmp
# expands to:
#   step1.py prot.pdb -d 4 --dry
#   step2.py -d 4 -l 1
#   step3.py -d 4 -s ngpb -p 4 -t $SCRATCH/tmp/mcce4-ngpb-tmp
#   step4.py --xts
```

Exit 0 for all steps; no `failed_conformers.txt`; apptainer instance `ngpb_<pid>_<time>` was started and stopped (`apptainer instance list` empty afterwards); tmp dir left empty.

### Timings (from `logs/step*.log` timestamps)

| step | `4lzt` | `4lzt_rep2` |
|---|---|---|
| step1 | 0.4 s | 0.3 s |
| step2 | 6.5 s | 6.7 s |
| step3 (`-p 4`, ngpb) | **84.6 s** (273 conformers, 222 charged ones sent to ngpb; without `--fly` each does the single- and multi-boundary solves) | 100.0 s (217 calls) |
| step4 (`--xts`) | 98.1 s | 101.5 s |
| total | 189.6 s wall (user 401.8 s) | 208.5 s |

`4lzt_s3rerun` step3 alone: 85.6 s wall, user 299.7 s.

### Process check (`ps_samples.log`, every 10 s; summary in `ps_ngpb_summary.txt`)

During step3 every sample showed **at most 4** `/usr/local/nextgenPB/src/ngpb --potfile options.pot --pqrfile {float,single,multi}.pqr` processes, each ≈ 100 % CPU (sum 325–395 %), each a child of `apptainer exec instance://…`; plus one `squashfuse_ll` for the instance. **No `mpirun`** at any time (0 matches). Samples with 1 ngpb are the tail of the Pool work queue between residues.

### pKa (`4lzt/pK.out`, the main reference)

```
  pH             pKa/Em  n(slope) 1000*chi2
NTR+A0001_        7.422     0.993     0.011
LYS+A0001_        9.578     0.990     0.022
ARG+A0005_       12.821     0.868     0.060
GLU-A0007_        3.343     0.952     0.127
LYS+A0013_       11.203     0.955     0.033
ARG+A0014_       13.575     0.906     0.003
HIS+A0015_        6.423     0.977     0.106
ASP-A0018_        2.270     0.920     0.061
TYR-A0020_       13.559     0.630     0.346
ARG+A0021_       13.292     0.789     0.046
TYR-A0023_       10.617     0.855     0.042
LYS+A0033_       10.715     0.951     0.043
GLU-A0035_        5.657     0.974     0.048
ARG+A0045_       12.934     0.823     1.247
ASP-A0048_        1.498     0.967     0.031
ASP-A0052_        2.366     0.944     0.205
TYR-A0053_        >14.0
ARG+A0061_       13.960     0.810     0.001
ASP-A0066_        2.350     0.921     0.982
ARG+A0068_        >14.0
ARG+A0073_       13.068     0.888     0.153
ASP-A0087_        2.075     0.985     0.012
LYS+A0096_       10.712     0.787     0.467
LYS+A0097_       10.877     0.891     0.033
ASP-A0101_        4.251     0.997     0.061
ARG+A0112_       12.962     0.915     0.044
ARG+A0114_       13.276     0.935     0.045
LYS+A0116_        9.571     0.961     0.059
ASP-A0119_        3.692     1.007     0.025
ARG+A0125_       13.151     0.922     0.002
ARG+A0128_       13.558     0.918     0.001
CTR-A0129_        2.574     0.924     0.011
```

sha256: `pK.out` 56fa66bd…b01b4e, `head3.lst` 8625b2af…abbf0, `step2_out.pdb` b0ef73f3…d4d1.

## 5. Reproducibility of the official pipeline — important for the comparison

The official pipeline is **not** run-to-run reproducible from scratch:

1. **step1** is deterministic (`step1_out.pdb` identical in both runs).
2. **step2** is not: `4lzt_rep2/step2_out.pdb` has 3497 vs 3532 atom lines, different H positions/conformers; hence `head3.lst` has 269 vs 274 lines and different conformer sets.
3. **step4** Monte Carlo uses `MONTE_SEED = -1` (time-based seed; hard-coded default in `step4.py`), override with `step4.py -u MONTE_SEED=<n>`.

With step1/2 held fixed, the official step3 **is** reproducible: `4lzt_s3rerun/head3.lst` is byte-identical to `4lzt/head3.lst`, and of 546 files in `energies/` only `SER01A0085_002.{opp,raw}` differ, by one last-digit rounding flip (0.007 vs 0.006 kcal/mol for the ARG+1A0005_005 pair). Same seed + (essentially) same energies → `4lzt_s3rerun/pK.out` and `4lzt_seeded/pK.out` are byte-identical.

pKa differences vs `4lzt/pK.out`:

| residue | 4lzt | 4lzt_seeded (same energies, seed 20261210) | Δ (MC noise only) | 4lzt_rep2 (full rerun) | Δ (full run-to-run) |
|---|---|---|---|---|---|
| NTR+A0001_ | 7.422 | 7.447 | 0.025 | 7.319 | -0.103 |
| LYS+A0001_ | 9.578 | 9.575 | -0.003 | 9.617 | 0.039 |
| ARG+A0005_ | 12.821 | 12.830 | 0.009 | 12.808 | -0.013 |
| GLU-A0007_ | 3.343 | 3.334 | -0.009 | 3.335 | -0.008 |
| LYS+A0013_ | 11.203 | 11.210 | 0.007 | 11.204 | 0.001 |
| ARG+A0014_ | 13.575 | 13.593 | 0.018 | 13.613 | 0.038 |
| HIS+A0015_ | 6.423 | 6.433 | 0.010 | 6.454 | 0.031 |
| ASP-A0018_ | 2.270 | 2.269 | -0.001 | 2.272 | 0.002 |
| TYR-A0020_ | 13.559 | 13.491 | -0.068 | 13.485 | -0.074 |
| ARG+A0021_ | 13.292 | 13.291 | -0.001 | 13.284 | -0.008 |
| TYR-A0023_ | 10.617 | 10.598 | -0.019 | 10.670 | 0.053 |
| LYS+A0033_ | 10.715 | 10.709 | -0.006 | 10.705 | -0.010 |
| GLU-A0035_ | 5.657 | 5.639 | -0.018 | 5.533 | -0.124 |
| ARG+A0045_ | 12.934 | 12.931 | -0.003 | 12.924 | -0.010 |
| ASP-A0048_ | 1.498 | 1.495 | -0.003 | 1.458 | -0.040 |
| ASP-A0052_ | 2.366 | 2.387 | 0.021 | 2.313 | -0.053 |
| TYR-A0053_ | >14.0 | >14.0 | - | >14.0 | - |
| ARG+A0061_ | 13.960 | 13.954 | -0.006 | 13.921 | -0.039 |
| ASP-A0066_ | 2.350 | 2.378 | 0.028 | 2.848 | **0.498** |
| ARG+A0068_ | >14.0 | >14.0 | - | 13.901 | - |
| ARG+A0073_ | 13.068 | 13.058 | -0.010 | 12.967 | -0.101 |
| ASP-A0087_ | 2.075 | 2.087 | 0.012 | 2.140 | 0.065 |
| LYS+A0096_ | 10.712 | 10.698 | -0.014 | 10.698 | -0.014 |
| LYS+A0097_ | 10.877 | 10.883 | 0.006 | 10.870 | -0.007 |
| ASP-A0101_ | 4.251 | 4.247 | -0.004 | 4.231 | -0.020 |
| ARG+A0112_ | 12.962 | 12.963 | 0.001 | 12.956 | -0.006 |
| ARG+A0114_ | 13.276 | 13.270 | -0.006 | 13.262 | -0.014 |
| LYS+A0116_ | 9.571 | 9.576 | 0.005 | 9.548 | -0.023 |
| ASP-A0119_ | 3.692 | 3.710 | 0.018 | 3.697 | 0.005 |
| ARG+A0125_ | 13.151 | 13.184 | 0.033 | 13.147 | -0.004 |
| ARG+A0128_ | 13.558 | 13.561 | 0.003 | 13.230 | **-0.328** |
| CTR-A0129_ | 2.574 | 2.563 | -0.011 | 2.574 | 0.000 |

So: MC noise alone is up to ~0.07 pH; a full rerun from scratch moves pKa by up to 0.5 pH. **The ±0.1 pKa criterion is only meaningful under a frozen-input protocol.**

### Recommended comparison protocol for the native build

1. Copy the step1/2 products of `reference/4lzt/` (everything except `energies/`, `head3.lst`, step4 outputs — see `scripts/run_4lzt_frozen.sh` part A) into a new run dir; do **not** rerun step1/step2.
2. Run the modified `step3.py -d 4 -s ngpb -p 4 -t <tmp>` with the native ngpb.
3. Compare to `reference/4lzt/` (or `4lzt_s3rerun/`, equivalent): `head3.lst` columns `epol` and `dsolv` (PB-derived; expected identical up to last-digit rounding), and `energies/*.opp|*.raw` pairwise values.
4. Run `step4.py --xts -u MONTE_SEED=20261210` and compare with `reference/4lzt_seeded/pK.out` (sha256 56ce6c4f…a9a63). Identical energies give an identical pK.out; small energy differences should stay within ±0.1 (MC noise alone ≈ 0.07).
5. For 1CCM: compare against the `direct` polarization energy -384.6169807614726 kT.

## 6. Notes / deviations from the plan

- Plan said `OPENBLAS_NUM_THREADS=1` is in the sif's `%environment`; it is not — only `OMP_NUM_THREADS=1` (plus PATH/LD_LIBRARY_PATH/MPIEXEC/DISPLAY). Setting it in the native wrapper is still harmless.
- Official image uses Rocky 9 distro libs (octave 7.3.0, MUMPS 5.5.1 sequential, boost 1.75, TBB 2020.3) and OpenMPI 4.1.8 from source; Ubuntu 24.04 apt will give different versions (expected roughly: octave 8.4, OpenMPI 4.1.6, MUMPS 5.6, oneTBB 2021 — to be confirmed by the build session). Differences at the ~1e-12 level are expected; >1e-4 would indicate a real problem.
- `/usr/bin/time` is not installed on the test host; timings use bash `time` and the run_mcce4 log timestamps.
- MCCE4 code untouched; only git-ignored `.sif` symlinks were added to `bin/`.
