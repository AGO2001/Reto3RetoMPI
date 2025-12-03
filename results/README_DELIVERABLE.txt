Deliverable package - Reto MPI

Included files:
- performance_report_final.txt   : final numeric performance table (speedup, efficiency)
- verification_report_with_checksums.txt : automatic verification serial vs MPI with per-iteration checksums (seed=42, iterations=50)
- performance_20251130_091728.txt : raw CSV used to compute the report

How to reproduce:
1. make all
2. ./run_tests.sh   # regenerates CSV
3. ./run_verify_checksums.sh  # runs verification using -c

Notes:
- MPI runs use mpirun --oversubscribe to allow P > available cores in this environment.
- If you need a compressed package, see delivery_package.tar.gz in this folder.
