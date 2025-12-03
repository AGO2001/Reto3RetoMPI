#!/bin/bash
set -euo pipefail
CSV=$(ls -t results/performance_*.txt | head -n1)
PRF="results/performance_report_fixed.txt"
VRF="results/verification_report_full.txt"
TMPDIR="results/verify_tmp_all"
mkdir -p "$TMPDIR"

# Generate fixed performance report
echo "N,density,procs,serial_ms,mpi_ms,speedup,efficiency" > "$PRF"
while IFS=',' read -r N density version procs time_ms; do
  if [ "$version" = "mpi" ]; then
    serial_time=$(awk -F',' -v n="$N" -v d="$density" '$1==n && $2==d && $3=="serial" {print $5; exit}' "$CSV" || true)
    if [ -z "$serial_time" ]; then
      echo "$N,$density,$procs,NA,$time_ms,NA,NA" >> "$PRF"
    else
      if (echo "$time_ms <= 0" | bc -l) >/dev/null 2>&1 && [ "$(echo "$time_ms <= 0" | bc -l)" -eq 1 ]; then
        echo "$N,$density,$procs,$serial_time,$time_ms,inf,0" >> "$PRF"
      else
        speedup=$(awk -v s="$serial_time" -v m="$time_ms" 'BEGIN{printf "%.3f", s/m}')
        efficiency=$(awk -v sp="$speedup" -v p="$procs" 'BEGIN{printf "%.3f", sp/p}')
        echo "$N,$density,$procs,$serial_time,$time_ms,$speedup,$efficiency" >> "$PRF"
      fi
    fi
  fi
done < <(tail -n +2 "$CSV")

# Verification for all unique MPI entries
echo "Verificación serial vs MPI (seed=42, iterations=50) - full" > "$VRF"
echo "CSV source: $CSV" >> "$VRF"
echo "" >> "$VRF"

awk -F',' 'NR>1 && $3=="mpi"{print $1","$2","$4}' "$CSV" | sort -u | while IFS=',' read -r N density procs; do
  echo "Verificando N=$N density=$density procs=$procs..." >> "$VRF"
  out_s="$TMPDIR/serial_${N}_${density}_iters50_seed42.txt"
  out_m="$TMPDIR/mpi_${N}_${density}_p${procs}_iters50_seed42.txt"

  ./cellular_automaton_serial $N $density 50 42 > "$out_s" 2>&1
  mpirun --oversubscribe -np $procs ./cellular_automaton_mpi $N $density 50 42 > "$out_m" 2>&1

  grep -oE "checksum=[0-9]+" "$out_s" | sed 's/checksum=//' > "$TMPDIR/cks_s.txt" || true
  grep -oE "checksum=[0-9]+" "$out_m" | sed 's/checksum=//' > "$TMPDIR/cks_m.txt" || true

  len_s=$(wc -l < "$TMPDIR/cks_s.txt" 2>/dev/null || echo 0)
  len_m=$(wc -l < "$TMPDIR/cks_m.txt" 2>/dev/null || echo 0)

  if [ "$len_s" -ne "$len_m" ]; then
    echo "  MISMATCH (different iteration counts): serial=$len_s mpi=$len_m" >> "$VRF"
  else
    if cmp -s "$TMPDIR/cks_s.txt" "$TMPDIR/cks_m.txt"; then
      avg_s=$(grep -oE "Velocidad promedio: *[0-9]+\.[0-9]+" "$out_s" | head -n1 | sed 's/Velocidad promedio: *//' || true)
      avg_m=$(grep -oE "Velocidad promedio: *[0-9]+\.[0-9]+" "$out_m" | head -n1 | sed 's/Velocidad promedio: *//' || true)
      time_s=$(grep -oE "Tiempo de ejecución: *[0-9]+(\.[0-9]+)? *ms" "$out_s" | sed -E 's/.*Tiempo de ejecución: *([0-9]+(\.[0-9]+)?) *ms.*/\1/' || true)
      time_m=$(grep -oE "Tiempo de ejecución: *[0-9]+(\.[0-9]+)? *ms" "$out_m" | sed -E 's/.*Tiempo de ejecución: *([0-9]+(\.[0-9]+)?) *ms.*/\1/' || true)
      echo "  MATCH - avg_velocity_serial=$avg_s avg_velocity_mpi=$avg_m time_serial_ms=$time_s time_mpi_ms=$time_m" >> "$VRF"
    else
      echo "  MISMATCH - checksums differ; diff excerpt:" >> "$VRF"
      diff -u "$TMPDIR/cks_s.txt" "$TMPDIR/cks_m.txt" | sed -n '1,8p' >> "$VRF" || true
    fi
  fi
  echo "" >> "$VRF"
done

rm -rf "$TMPDIR"

echo "Done: $PRF and $VRF"
