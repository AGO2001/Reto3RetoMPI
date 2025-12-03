#!/bin/bash
# Script para ejecutar pruebas de rendimiento y comparación

# Colores para output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

echo "=========================================="
echo "  Pruebas de Rendimiento - Autómata Celular"
echo "=========================================="
echo ""

# Parámetros de prueba
ROAD_LENGTHS=(1000 5000 10000 50000 100000)
DENSITIES=(0.1 0.3 0.5 0.7 0.9)
ITERATIONS=1000
NUM_RUNS=3

# Crear directorio de resultados
mkdir -p results
TIMESTAMP=$(date +%Y%m%d_%H%M%S)
RESULTS_FILE="results/performance_${TIMESTAMP}.txt"

echo "Iniciando pruebas..."
echo "Parámetros:"
echo "  Iteraciones: $ITERATIONS"
echo "  Ejecuciones por prueba: $NUM_RUNS"
echo "  Resultados: $RESULTS_FILE"
echo ""

# Función para ejecutar versión serial
run_serial() {
    local N=$1
    local density=$2
    local iters=$3
    
    echo -n "  Serial (N=$N, density=$density): "
    
    local total_time=0
    for i in $(seq 1 $NUM_RUNS); do
        # Capturar toda la salida y eliminar posibles secuencias ANSI
        out=$(./cellular_automaton_serial $N $density $iters 2>&1 | sed -r 's/\x1B\[[0-9;]*[mK]//g')
        # Extraer número de milisegundos: 'Tiempo de ejecución: <num> ms'
        time=$(echo "$out" | sed -nE 's/.*Tiempo de ejecución: *([0-9]+(\.[0-9]+)?) *ms.*/\1/p')
        if [ -z "$time" ]; then
            echo "\n    WARNING: no se pudo extraer tiempo de ejecución en una corrida; guardando 0" >&2
            time=0
        fi
        total_time=$(echo "$total_time + $time" | bc)
    done
    
    # Evitar division by zero en bc
    avg_time=$(echo "scale=2; $total_time / $NUM_RUNS" | bc)
    echo "${GREEN}${avg_time} ms${NC}"
    # Serial registra processes=1 para consistencia
    echo "$N,$density,serial,1,$avg_time" >> $RESULTS_FILE
}

# Función para ejecutar versión MPI
run_mpi() {
    local N=$1
    local density=$2
    local iters=$3
    local procs=$4
    
    echo -n "  MPI P=$procs (N=$N, density=$density): "
    
    local total_time=0
    for i in $(seq 1 $NUM_RUNS); do
        out=$(mpirun --oversubscribe -np $procs ./cellular_automaton_mpi $N $density $iters 2>&1 | sed -r 's/\x1B\[[0-9;]*[mK]//g')
        time=$(echo "$out" | sed -nE 's/.*Tiempo de ejecución: *([0-9]+(\.[0-9]+)?) *ms.*/\1/p')
        if [ -z "$time" ]; then
            echo "\n    WARNING: no se pudo extraer tiempo de ejecución en una corrida MPI P=$procs; guardando 0" >&2
            time=0
        fi
        total_time=$(echo "$total_time + $time" | bc)
    done
    
    avg_time=$(echo "scale=2; $total_time / $NUM_RUNS" | bc)
    echo "${GREEN}${avg_time} ms${NC}"
    echo "$N,$density,mpi,$procs,$avg_time" >> $RESULTS_FILE
}

# Encabezado del archivo de resultados
echo "road_length,density,version,processes,time_ms" > $RESULTS_FILE

# Pruebas con diferentes longitudes de carretera
echo "=== Pruebas variando longitud de carretera ==="
for N in "${ROAD_LENGTHS[@]}"; do
    echo "Probando N=$N..."
    run_serial $N 0.3 $ITERATIONS
    
    # Probar con diferentes números de procesos
    for procs in 2 4 8; do
        run_mpi $N 0.3 $ITERATIONS $procs
    done
    echo ""
done

# Pruebas con diferentes densidades
echo "=== Pruebas variando densidad ==="
for density in "${DENSITIES[@]}"; do
    echo "Probando density=$density..."
    run_serial 10000 $density $ITERATIONS
    
    for procs in 2 4 8; do
        run_mpi 10000 $density $ITERATIONS $procs
    done
    echo ""
done

echo ""
echo "=========================================="
echo "  Pruebas completadas"
echo "  Resultados guardados en: $RESULTS_FILE"
echo "=========================================="

