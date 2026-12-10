# Vendored sources for `build_ngpb.sh`

Unmodified upstream source archives of the libraries `build_ngpb.sh` compiles from
source. They are exactly the files used for the validated build (official
NextGenPB_v1.0.0 `.sif` reproduced byte-for-byte in MCCE4 4lzt energies), so the
build no longer depends on these sites being reachable. `build_ngpb.sh` checks each
file against `SHA256SUMS` before use; a missing file is downloaded from the URL
below (unless `OFFLINE=1`).

| File | Version | Upstream URL | License |
|---|---|---|---|
| `NextGenPB-NextGenPB_v1.0.0.tar.gz` | tag `NextGenPB_v1.0.0`, commit `00c5e01dc5ffb0c3a3362761fa612aceef986fa8` | https://github.com/concept-lab/NextGenPB/archive/NextGenPB_v1.0.0.tar.gz | GPL-3.0 (`COPYING` inside) |
| `nanoshaper-845dd02249bc12a5d631470f4009ad1f65ae8e95-src.tar.gz` | commit `845dd022` (master, 2025-06-13), `src/` only | https://gitlab.iit.it/SDecherchi/nanoshaper/-/archive/845dd02249bc12a5d631470f4009ad1f65ae8e95/nanoshaper-845dd02249bc12a5d631470f4009ad1f65ae8e95.tar.gz?path=src | GPL-3.0-or-later (per-file headers) |
| `nanoshaper-845dd02249bc12a5d631470f4009ad1f65ae8e95-CMakeLists_so.txt` | same commit | https://gitlab.iit.it/SDecherchi/nanoshaper/-/raw/845dd02249bc12a5d631470f4009ad1f65ae8e95/CMakeLists_so.txt | GPL-3.0-or-later |
| `lis-2.1.6.zip` | 2.1.6 | https://www.ssisc.org/lis/dl/lis-2.1.6.zip | LIS license, BSD-style (`COPYING` inside) |
| `octave_file_io-1.0.91.tar.gz` | tag `v1.0.91` | https://github.com/carlodefalco/octave_file_io/archive/refs/tags/v1.0.91.tar.gz | GPL-3.0 (`COPYING` inside) |
| `bimpp-NextGenPB-v0.0.01.tar.gz` | tag `NextGenPB-v0.0.01` | https://github.com/carlodefalco/bimpp/archive/refs/tags/NextGenPB-v0.0.01.tar.gz | GPL-3.0 (`COPYING` inside) |

The NanoShaper commit is the one built into the official NextGenPB_v1.0.0 Apptainer
image; other mid-2025 NanoShaper commits change the surface code and give different
energies.

Not vendored: the apt packages installed by the `deps` stage (OpenMPI, MUMPS, p4est,
octave, OpenBLAS, CGAL, Boost, ...) and MCCE4's conda environment.
