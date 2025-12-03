#!/bin/bash
set -euo pipefail
CSV='results/performance_20251130_091728.txt'
VR='results/verification_report_with_checksums.txt'
TMP='results/verify_tmp_checksums'
rm -rf "$TMP" "$VR"
mkdir -p "$TMP"

echo "Verificación serial vs MPI (seed=42, iterations=50, with -c)" > "$VR"
echo "CSV: $CSV" >> "$VR"
echo "" >> "$VR"

awk -F',' 'NR>1 && $3=="mpi"{print $1","$2","$4}' "$CSV" | sort -u | while IFS=',' read -r N density procs; do
  echo "Verificando N=$N density=$density procs=$procs..." >> "$VR"
  out_s="$TMP/serial_${N}_${density}_iters50_seed42.txt"
  out_m="$TMP/mpi_${N}_${density}_p${procs}_iters50_seed42.txt"

  echo "  running serial (N=$N density=$density) with -c..." >> "$VR"
  ./cellular_automaton_serial $N $density 50 42 -c > "$out_s" 2>&1 || true
  echo "  running mpi (P=$procs) with -c..." >> "$VR"
  mpirun --oversubscribe -np $procs ./cellular_automaton_mpi $N $density 50 42 -c > "$out_m" 2>&1 || true

  grep -oE "checksum=[0-9]+" "$out_s" | sed 's/checksum=//' > "$TMP/cks_s.txt" || true
  grep -oE "checksum=[0-9]+" "$out_m" | sed 's/checksum=//' > "$TMP/cks_m.txt" || true

  len_s=$(wc -l < "$TMP/cks_s.txt" 2>/dev/null || echo 0)
  len_m=$(wc -l < "$TMP/cks_m.txt" 2>/dev/null || echo 0)

  if [ "$len_s" -ne "$len_m" ]; then
    echo "  MISMATCH (different iteration counts): serial=$len_s mpi=$len_m" >> "$VR"
    echo "  --- serial head ---" >> "$VR"; sed -n '1,20p' "$out_s" >> "$VR" || true
    echo "  --- mpi head ---" >> "$VR"; sed -n '1,20p' "$out_m" >> "$VR" || true
  else
    if [ "$len_s" -eq 0 ]; then
      echo "  WARNING: no checksum lines found in outputs" >> "$VR"
      echo "  --- serial head ---" >> "$VR"; sed -n '1,20p' "$out_s" >> "$VR" || true
      echo "  --- mpi head ---" >> "$VR"; sed -n '1,20p' "$out_m" >> "$VR" || true
    else
      if cmp -s "$TMP/cks_s.txt" "$TMP/cks_m.txt"; then
        avg_s=$(grep -oE "Velocidad promedio: *[0-9]+\.[0-9]+" "$out_s" | head -n1 | sed 's/Velocidad promedio: *//' || true)
        avg_m=$(grep -oE "Velocidad promedio: *[0-9]+\.[0-9]+" "$out_m" | head -n1 | sed 's/Velocidad promedio: *//' || true)
        time_s=$(grep -oE "Tiempo de ejecución: *[0-9]+(\.[0-9]+)? *ms" "$out_s" | sed -E 's/.*Tiempo de ejecución: *([0-9]+(\.[0-9]+)?) *ms.*/\1/' || true)
        time_m=$(grep -oE "Tiempo de ejecución: *[0-9]+(\.[0-9]+)? *ms" "$out_m" | sed -E 's/.*Tiempo de ejecución: *([0-9]+(\.[0-9]+)?) *ms.*/\1/' || true)
        echo "  MATCH - avg_velocity_serial=$avg_s avg_velocity_mpi=$avg_m time_serial_ms=$time_s time_mpi_ms=$time_m" >> "$VR"
      else
        echo "  MISMATCH - checksums differ; diff excerpt:" >> "$VR"
        diff -u "$TMP/cks_s.txt" "$TMP/cks_m.txt" | sed -n '1,12p' >> "$VR" || true
      fi
    fi
  fi
  echo "" >> "$VR"
done

rm -rf "$TMP"
echo "Done: $VR" >> "$VR"
echo "Done"
