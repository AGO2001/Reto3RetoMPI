#!/bin/bash
# Script para ejecutar en el cluster con SLURM o PBS

# Configuración SLURM (ajustar según el sistema)
#SBATCH --job-name=cellular_automaton
#SBATCH --output=results/job_%j.out
#SBATCH --error=results/job_%j.err
#SBATCH --time=00:30:00
#SBATCH --nodes=1
#SBATCH --ntasks-per-node=8
#SBATCH --cpus-per-task=1

# O para PBS (descomentar si es necesario):
#PBS -N cellular_automaton
#PBS -o results/job.out
#PBS -e results/job.err
#PBS -l walltime=00:30:00
#PBS -l nodes=1:ppn=8

echo "=========================================="
echo "  Ejecutando en Cluster"
echo "  Nodo: $(hostname)"
echo "  Fecha: $(date)"
echo "=========================================="
echo ""

# Cargar módulos necesarios (ajustar según el cluster)
# module load gcc
# module load openmpi

# Compilar
echo "Compilando..."
make clean
make all

if [ $? -ne 0 ]; then
    echo "Error en la compilación"
    exit 1
fi

# Crear directorio de resultados
mkdir -p results

# Parámetros de prueba
N=100000
DENSITY=0.3
ITERATIONS=1000

echo "Parámetros:"
echo "  N: $N"
echo "  Densidad: $DENSITY"
echo "  Iteraciones: $ITERATIONS"
echo ""

# Ejecutar versión serial
echo "=== Ejecutando versión Serial ==="
./cellular_automaton_serial $N $DENSITY $ITERATIONS | tee results/serial_${N}_${DENSITY}.txt

# Ejecutar versión MPI con diferentes números de procesos
for PROCS in 2 4 8; do
    echo ""
    echo "=== Ejecutando versión MPI con $PROCS procesos ==="
    mpirun -np $PROCS ./cellular_automaton_mpi $N $DENSITY $ITERATIONS | tee results/mpi_${PROCS}_${N}_${DENSITY}.txt
done

echo ""
echo "=========================================="
echo "  Ejecución completada"
echo "=========================================="

