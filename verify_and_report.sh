#!/bin/bash
set -euo pipefail

CSV=$(ls -t results/performance_*.txt | head -n1)
REPORT="results/performance_report.txt"
VERIFY="results/verification_report.txt"
TMPDIR="results/verify_tmp"
mkdir -p "$TMPDIR"

echo "Generando informe de rendimiento a partir de $CSV" > "$REPORT"
echo "CSV: $CSV" >> "$REPORT"
echo "" >> "$REPORT"

echo "Resumen por caso (speedup, eficiencia):" >> "$REPORT"
echo "N,density,procs,serial_ms,mpi_ms,speedup,efficiency" >> "$REPORT"

# Preload CSV into awk-friendly format
awk -F',' 'NR>1{print}' "$CSV" | \
while IFS=',' read -r N density version procs time_ms; do
    if [ "$version" = "mpi" ]; then
        # find matching serial time
        serial_time=$(awk -F',' -v n="$N" -v d="$density" '$1==n && $2==d && $3=="serial" {print $5; exit}' "$CSV")
        # if serial_time empty, skip
        if [ -z "$serial_time" ]; then
            serial_time="NA"
            speedup="NA"
            efficiency="NA"
        else
            # avoid division by zero
            if (( $(echo "$time_ms <= 0" | bc -l) )); then
                speedup="inf"
                efficiency="0"
            else
                speedup=$(awk -v s="$serial_time" -v m="$time_ms" 'BEGIN{printf "%.3f", s/m}')
                efficiency=$(awk -v sp="$speedup" -v p="$procs" 'BEGIN{printf "%.3f", sp/p}')
            fi
        fi
        echo "$N,$density,$procs,$serial_time,$time_ms,$speedup,$efficiency" >> "$REPORT"
    fi
done

# Verification: run short deterministic runs (iterations=50, seed=42) for mpi rows
echo "" > "$VERIFY"
echo "Verificación serial vs MPI (seed=42, iterations=50)" >> "$VERIFY"
echo "CSV source: $CSV" >> "$VERIFY"
echo "" >> "$VERIFY"

awk -F',' 'NR>1 && $3=="mpi"{print $1","$2","$4}' "$CSV" | sort -u | \
while IFS=',' read -r N density procs; do
    echo "Verificando N=$N density=$density procs=$procs..." >> "$VERIFY"
    out_serial="$TMPDIR/serial_${N}_${density}_iters50_seed42.txt"
    out_mpi="$TMPDIR/mpi_${N}_${density}_p${procs}_iters50_seed42.txt"

    # run serial and mpi (quiet)
    ./cellular_automaton_serial $N $density 50 42 > "$out_serial" 2>&1
    mpirun --oversubscribe -np $procs ./cellular_automaton_mpi $N $density 50 42 > "$out_mpi" 2>&1

    # extract checksums per iteration
    grep -oE "checksum=[0-9]+" "$out_serial" | sed 's/checksum=//' > "$TMPDIR/cks_serial.txt"
    grep -oE "checksum=[0-9]+" "$out_mpi" | sed 's/checksum=//' > "$TMPDIR/cks_mpi.txt"

    # compare sequences length first
    len_s=$(wc -l < "$TMPDIR/cks_serial.txt" | tr -d ' ')
    len_m=$(wc -l < "$TMPDIR/cks_mpi.txt" | tr -d ' ')

    if [ "$len_s" -ne "$len_m" ]; then
        echo "  MISMATCH (different iteration counts): serial=$len_s mpi=$len_m" >> "$VERIFY"
    else
        if cmp -s "$TMPDIR/cks_serial.txt" "$TMPDIR/cks_mpi.txt"; then
            # extract avg velocity lines
            avg_s=$(grep -oE "Velocidad promedio: *[0-9]+\.[0-9]+" "$out_serial" | head -n1 | sed 's/Velocidad promedio: *//')
            avg_m=$(grep -oE "Velocidad promedio: *[0-9]+\.[0-9]+" "$out_mpi" | head -n1 | sed 's/Velocidad promedio: *//')
            time_s=$(grep -oE "Tiempo de ejecución: *[0-9]+(\.[0-9]+)? *ms" "$out_serial" | sed -E 's/.*Tiempo de ejecución: *([0-9]+(\.[0-9]+)?) *ms.*/\1/')
            time_m=$(grep -oE "Tiempo de ejecución: *[0-9]+(\.[0-9]+)? *ms" "$out_mpi" | sed -E 's/.*Tiempo de ejecución: *([0-9]+(\.[0-9]+)?) *ms.*/\1/')
            echo "  MATCH - avg_velocity_serial=$avg_s avg_velocity_mpi=$avg_m time_serial_ms=$time_s time_mpi_ms=$time_m" >> "$VERIFY"
        else
            # write first differing iteration
            diff_line=$(diff -u "$TMPDIR/cks_serial.txt" "$TMPDIR/cks_mpi.txt" | sed -n '1,5p')
            echo "  MISMATCH - checksums differ; diff excerpt:" >> "$VERIFY"
            echo "$diff_line" >> "$VERIFY"
        fi
    fi
    echo "" >> "$VERIFY"
done

# Cleanup temp files
rm -rf "$TMPDIR"

echo "Informes generados: $REPORT and $VERIFY"
