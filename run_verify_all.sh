#!/bin/bash
set -euo pipefail

CSV=$(ls -t results/performance_*.txt | head -n1)
PRF="results/performance_report_fixed.txt"
VRF="results/verification_report_full.txt"
TMP="results/verify_tmp_all"
mkdir -p "$TMP"

# Build fixed performance report
awk -F',' 'NR==1{next} $3=="mpi"{key=$1","$2","$4; mpi[key]=$5} $3=="serial"{ser[$1","$2]=$5} END{print "N,density,procs,serial_ms,mpi_ms,speedup,efficiency"; for(k in mpi){split(k,a,","); split(a[2],rest,"\""); # ignore
  split(kparts,k,"");} }' "$CSV" >/dev/null 2>&1 || true

# Simpler approach to avoid awk ordering issues
echo "N,density,procs,serial_ms,mpi_ms,speedup,efficiency" > "$PRF"
awk -F',' 'NR>1{print}' "$CSV" | while IFS=',' read -r N density version procs time_ms; do
  if [ "$version" = "mpi" ]; then
    serial_time=$(awk -F',' -v n="$N" -v d="$density" '$1==n && $2==d && $3=="serial" {print $5; exit}' "$CSV")
    if [ -z "$serial_time" ]; then
      echo "$N,$density,$procs,NA,$time_ms,NA,NA" >> "$PRF"
    else
      if (( $(echo "$time_ms <= 0" | bc -l) )); then
        echo "$N,$density,$procs,$serial_time,$time_ms,inf,0" >> "$PRF"
      else
        speedup=$(awk -v s="$serial_time" -v m="$time_ms" 'BEGIN{printf "%.3f", s/m}')
        efficiency=$(awk -v sp="$speedup" -v p="$procs" 'BEGIN{printf "%.3f", sp/p}')
        echo "$N,$density,$procs,$serial_time,$time_ms,$speedup,$efficiency" >> "$PRF"
      fi
    fi
  fi
done

# Verification runs
echo "Verificación serial vs MPI (seed=42, iterations=50) - full" > "$VRF"
echo "CSV source: $CSV" >> "$VRF"
echo "" >> "$VRF"

awk -F',' 'NR>1 && $3=="mpi"{print $1","$2","$4}' "$CSV" | sort -u | while IFS=',' read -r N density procs; do
  echo "Verificando N=$N density=$density procs=$procs..." >> "$VRF"
  out_s="$TMP/serial_${N}_${density}_iters50_seed42.txt"
  out_m="$TMP/mpi_${N}_${density}_p${procs}_iters50_seed42.txt"

  ./cellular_automaton_serial $N $density 50 42 > "$out_s" 2>&1
  mpirun --oversubscribe -np $procs ./cellular_automaton_mpi $N $density 50 42 > "$out_m" 2>&1

  # extract checksums
  grep -oE "checksum=[0-9]+" "$out_s" | sed 's/checksum=//' > "$TMP/cks_s.txt" || true
  grep -oE "checksum=[0-9]+" "$out_m" | sed 's/checksum=//' > "$TMP/cks_m.txt" || true

  len_s=$(wc -l < "$TMP/cks_s.txt" 2>/dev/null || echo 0)
  len_m=$(wc -l < "$TMP/cks_m.txt" 2>/dev/null || echo 0)

  if [ "$len_s" -ne "$len_m" ]; then
    echo "  MISMATCH (different iteration counts): serial=$len_s mpi=$len_m" >> "$VRF"
  else
    if cmp -s "$TMP/cks_s.txt" "$TMP/cks_m.txt"; then
      avg_s=$(grep -oE "Velocidad promedio: *[0-9]+\.[0-9]+" "$out_s" | head -n1 | sed 's/Velocidad promedio: *//') || avg_s="NA"
      avg_m=$(grep -oE "Velocidad promedio: *[0-9]+\.[0-9]+" "$out_m" | head -n1 | sed 's/Velocidad promedio: *//') || avg_m="NA"
      time_s=$(grep -oE "Tiempo de ejecución: *[0-9]+(\.[0-9]+)? *ms" "$out_s" | sed -E 's/.*Tiempo de ejecución: *([0-9]+(\.[0-9]+)?) *ms.*/\1/') || time_s="NA"
      time_m=$(grep -oE "Tiempo de ejecución: *[0-9]+(\.[0-9]+)? *ms" "$out_m" | sed -E 's/.*Tiempo de ejecución: *([0-9]+(\.[0-9]+)?) *ms.*/\1/') || time_m="NA"
      echo "  MATCH - avg_velocity_serial=$avg_s avg_velocity_mpi=$avg_m time_serial_ms=$time_s time_mpi_ms=$time_m" >> "$VRF"
    else
      diff_line=$(diff -u "$TMP/cks_s.txt" "$TMP/cks_m.txt" | sed -n '1,8p') || diff_line="(diff produced no output)"
      echo "  MISMATCH - checksums differ; diff excerpt:" >> "$VRF"
      echo "$diff_line" >> "$VRF"
    fi
  fi
  echo "" >> "$VRF"
done

rm -rf "$TMP"

echo "Done: $PRF and $VRF"
