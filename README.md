# Autómata Celular de Tráfico - Implementación Serial y Paralela con MPI

## Descripción

Este proyecto implementa un autómata celular que modela el flujo de tráfico en una carretera circular (rotonda). El modelo simula el movimiento de vehículos según reglas simples: si el espacio delante está vacío, el vehículo avanza; de lo contrario, permanece en su posición.

## Características

- **Versión Serial**: Implementación secuencial del autómata celular
- **Versión Paralela**: Implementación distribuida usando MPI
- **Profiling**: Herramientas para análisis de rendimiento (gprof, perf)
- **Optimización**: Análisis de CPU y memoria

## Estructura del Proyecto

```
.
├── cellular_automaton_serial.cpp  # Implementación serial
├── cellular_automaton_mpi.cpp     # Implementación paralela con MPI
├── Makefile                        # Script de compilación
├── run_tests.sh                    # Script de pruebas de rendimiento
├── profile_analysis.sh             # Script de análisis de profiling
└── README.md                       # Este archivo
```

## Requisitos

- Compilador C++ (g++ o clang++)
- MPI (OpenMPI o MPICH)
- Make
- Herramientas de profiling (opcional): gprof, perf

## Compilación

### Compilar ambas versiones
```bash
make all
```

### Compilar solo versión serial
```bash
make serial
```

### Compilar solo versión MPI
```bash
make mpi
```

### Compilar con profiling (gprof)
```bash
make profile-serial
make profile-mpi
```

### Compilar versión de debug
```bash
make debug-serial
make debug-mpi
```

## Uso

### Versión Serial

```bash
./cellular_automaton_serial [N] [density] [iterations] [-v]
```

Parámetros:
- `N`: Longitud de la carretera (default: 1000)
- `density`: Densidad de coches 0.0-1.0 (default: 0.3)
- `iterations`: Número de iteraciones (default: 1000)
- `-v`: Modo verbose (opcional)

Ejemplo:
```bash
./cellular_automaton_serial 10000 0.3 1000 -v
```

### Versión MPI

```bash
mpirun -np <num_procesos> ./cellular_automaton_mpi [N] [density] [iterations] [-v]
```

Ejemplo:
```bash
mpirun -np 4 ./cellular_automaton_mpi 10000 0.3 1000 -v
```

## Ejecución de Pruebas

### Pruebas de rendimiento
```bash
chmod +x run_tests.sh
./run_tests.sh
```

Este script ejecuta pruebas con diferentes parámetros y guarda los resultados en `results/performance_*.txt`.

### Análisis de profiling
```bash
chmod +x profile_analysis.sh
./profile_analysis.sh
```

Este script genera reportes de profiling usando gprof y perf.

## Modelo del Autómata Celular

### Reglas de Actualización

El estado de cada celda en el tiempo t+1 depende de tres valores en el tiempo t:
- `R_t(i-1)`: Celda izquierda
- `R_t(i)`: Celda actual
- `R_t(i+1)`: Celda derecha

**Regla principal**: Si hay un coche (`R_t(i) = 1`) y el espacio delante está vacío (`R_t(i+1) = 0`), el coche avanza.

### Condiciones de Frontera

Se utilizan condiciones de frontera periódicas, simulando una rotonda:
- `R_t(0) = R_t(N)`
- `R_t(N+1) = R_t(1)`

### Velocidad Promedio

La velocidad promedio se calcula como:
```
velocidad = (número de coches que se movieron) / (total de coches)
```

## Estrategia de Paralelización

### División de Datos

- La carretera de longitud N se divide en segmentos entre P procesos
- Cada proceso maneja aproximadamente N/P celdas
- Se utilizan "ghost cells" para manejar las fronteras entre procesos

### Comunicación

- **Comunicación asíncrona**: Se utilizan `MPI_Isend` e `MPI_Irecv` para comunicación no bloqueante
- **Sincronización**: `MPI_Waitall` asegura que todas las comunicaciones completen antes de continuar
- **Reducción global**: `MPI_Allreduce` para calcular la velocidad promedio total

### Ventajas de la Paralelización

1. **Escalabilidad**: El tiempo de cómputo se reduce proporcionalmente al número de procesos
2. **Memoria distribuida**: Cada proceso solo mantiene su segmento local
3. **Comunicación mínima**: Solo se comunican las fronteras entre procesos vecinos

## Análisis de Rendimiento

### Métricas a Considerar

1. **Tiempo de ejecución**: Tiempo total de la simulación
2. **Speedup**: `S = T_serial / T_parallel`
3. **Eficiencia**: `E = S / P` donde P es el número de procesos
4. **Overhead de comunicación**: Tiempo gastado en comunicación vs. cómputo

### Factores que Afectan el Rendimiento

- **Tamaño del problema (N)**: Problemas más grandes muestran mejor escalabilidad
- **Número de procesos (P)**: Demasiados procesos pueden aumentar el overhead
- **Densidad de coches**: Afecta el patrón de comunicación
- **Latencia de red**: En clusters distribuidos, la latencia puede ser significativa

## Optimizaciones Implementadas

1. **Comunicación asíncrona**: Reduce el tiempo de espera
2. **Optimización de compilador**: Flags `-O3` para optimización agresiva
3. **Estructuras de datos eficientes**: Uso de `std::vector` con reserva de memoria
4. **Minimización de comunicaciones**: Solo se comunican las fronteras necesarias

## Resultados Esperados

El análisis de rendimiento debería mostrar:
- Speedup cercano al número de procesos para problemas grandes
- Eficiencia decreciente con más procesos (ley de Amdahl)
- Overhead de comunicación creciente con el número de procesos

## Autores

[Agregar nombres de los integrantes del grupo]

## Referencias

- Documento de especificación del ejercicio
- Material de apoyo en video adjunto

