# Guía de Uso - Autómata Celular de Tráfico

## Inicio Rápido

### 1. Compilación

```bash
# Compilar ambas versiones
make all

# O compilar individualmente
make serial    # Solo versión serial
make mpi       # Solo versión MPI
```

### 2. Ejecución Básica

#### Versión Serial
```bash
./cellular_automaton_serial [N] [density] [iterations] [-v]
```

Ejemplo:
```bash
./cellular_automaton_serial 10000 0.3 1000 -v
```

#### Versión MPI
```bash
mpirun -np <num_procesos> ./cellular_automaton_mpi [N] [density] [iterations] [-v]
```

Ejemplo:
```bash
mpirun -np 4 ./cellular_automaton_mpi 10000 0.3 1000 -v
```

## Ejecución en Cluster

### Con SLURM

1. Editar `run_cluster.sh` con los parámetros del cluster
2. Enviar el trabajo:
```bash
sbatch run_cluster.sh
```

3. Ver el estado:
```bash
squeue -u $USER
```

4. Ver resultados:
```bash
cat results/job_*.out
```

### Con PBS/Torque

1. Editar `run_cluster.sh` (descomentar líneas PBS)
2. Enviar el trabajo:
```bash
qsub run_cluster.sh
```

3. Ver el estado:
```bash
qstat
```

## Pruebas de Rendimiento

### Ejecutar Suite Completa de Pruebas

```bash
chmod +x run_tests.sh
./run_tests.sh
```

Este script ejecuta múltiples pruebas con diferentes parámetros y guarda los resultados en `results/performance_*.txt`.

### Análisis de Resultados

Una vez ejecutadas las pruebas, analizar los resultados:

```bash
# Instalar dependencias Python
pip install -r requirements.txt

# Ejecutar análisis
python3 analysis_tool.py [archivo_resultados.txt]
```

Si no se especifica archivo, usará el más reciente en `results/`.

El análisis genera:
- `results/speedup_analysis.png`: Gráficos de speedup y eficiencia
- `results/scalability_analysis.png`: Gráficos de escalabilidad
- `results/performance_report.txt`: Reporte de texto con estadísticas

## Profiling

### Con gprof

```bash
# Compilar con profiling
make profile-serial
make profile-mpi

# Ejecutar
./cellular_automaton_serial_profile 10000 0.3 1000

# Analizar
gprof ./cellular_automaton_serial_profile gmon.out > profile_report.txt
```

### Con perf (Linux)

```bash
# Análisis básico
perf stat ./cellular_automaton_serial 10000 0.3 1000

# Análisis detallado
perf record ./cellular_automaton_serial 10000 0.3 1000
perf report

# Para MPI
perf stat mpirun -np 4 ./cellular_automaton_mpi 10000 0.3 1000
```

### Script Automatizado

```bash
chmod +x profile_analysis.sh
./profile_analysis.sh
```

## Parámetros Recomendados

### Para Pruebas Rápidas
- N = 1000
- Density = 0.3
- Iterations = 100

### Para Análisis de Rendimiento
- N = 10000 - 100000
- Density = 0.1, 0.3, 0.5, 0.7, 0.9
- Iterations = 1000

### Para Análisis de Escalabilidad
- N = 50000, 100000, 500000
- Procesos = 1, 2, 4, 8, 16

## Solución de Problemas

### Error: "mpirun: command not found"
- Instalar MPI: `sudo apt-get install openmpi-bin libopenmpi-dev` (Ubuntu/Debian)
- O cargar módulo en cluster: `module load openmpi`

### Error: "make: mpic++: Command not found"
- Verificar instalación de MPI
- Ajustar `MPICXX` en el Makefile según el sistema

### Resultados Inconsistentes
- Verificar que la versión MPI use la misma semilla o semillas diferentes por proceso
- Asegurar que las comunicaciones se completen antes de continuar

### Rendimiento Pobre
- Verificar que el problema sea suficientemente grande (N > 1000 * P)
- Revisar latencia de red en clusters distribuidos
- Usar comunicación asíncrona (ya implementada)

## Estructura de Archivos Generados

```
results/
├── performance_YYYYMMDD_HHMMSS.txt    # Resultados de pruebas
├── speedup_analysis.png                # Gráficos de speedup
├── scalability_analysis.png           # Gráficos de escalabilidad
├── performance_report.txt              # Reporte de análisis
└── job_*.out / job_*.err               # Outputs de trabajos en cluster

profiling_results/
├── gprof_serial.txt                    # Profiling serial (gprof)
├── gprof_mpi.txt                       # Profiling MPI (gprof)
├── perf_serial.txt                     # Profiling serial (perf)
└── perf_mpi.txt                        # Profiling MPI (perf)
```

## Próximos Pasos

1. Ejecutar pruebas básicas para verificar funcionamiento
2. Ejecutar suite completa de pruebas
3. Analizar resultados con `analysis_tool.py`
4. Realizar profiling para identificar cuellos de botella
5. Generar gráficos y tablas para el documento
6. Completar el documento PDF usando `documento_template.md`

