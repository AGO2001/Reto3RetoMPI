#!/bin/bash
# Script para análisis de profiling con gprof y perf

echo "=========================================="
echo "  Análisis de Profiling"
echo "=========================================="
echo ""

# Parámetros de prueba
N=10000
DENSITY=0.3
ITERATIONS=1000

# Crear directorio de resultados de profiling
mkdir -p profiling_results

echo "Compilando versiones con profiling..."
make profile-serial profile-mpi

echo ""
echo "=== Ejecutando profiling Serial ==="
./cellular_automaton_serial_profile $N $DENSITY $ITERATIONS
gprof ./cellular_automaton_serial_profile gmon.out > profiling_results/gprof_serial.txt
echo "Resultado guardado en: profiling_results/gprof_serial.txt"

echo ""
echo "=== Ejecutando profiling MPI (4 procesos) ==="
mpirun -np 4 ./cellular_automaton_mpi_profile $N $DENSITY $ITERATIONS
# Nota: gprof con MPI requiere análisis por proceso
gprof ./cellular_automaton_mpi_profile gmon.out > profiling_results/gprof_mpi.txt
echo "Resultado guardado en: profiling_results/gprof_mpi.txt"

echo ""
echo "=== Análisis con perf (si está disponible) ==="
if command -v perf &> /dev/null; then
    echo "Ejecutando perf stat (serial)..."
    perf stat -o profiling_results/perf_serial.txt ./cellular_automaton_serial $N $DENSITY $ITERATIONS
    
    echo "Ejecutando perf stat (MPI 4 procesos)..."
    perf stat -o profiling_results/perf_mpi.txt mpirun -np 4 ./cellular_automaton_mpi $N $DENSITY $ITERATIONS
    
    echo "Resultados guardados en: profiling_results/perf_*.txt"
else
    echo "perf no está disponible en este sistema"
fi

echo ""
echo "=========================================="
echo "  Profiling completado"
echo "=========================================="

