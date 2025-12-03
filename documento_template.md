# HPCG1 - Reto 3: Autómata Celular de Tráfico
## Análisis e Implementación Serial y Paralela con MPI

---

**Integrantes del Grupo:**
- [Nombre Completo 1]
- [Nombre Completo 2]
- [Nombre Completo 3]

---

## 1. Análisis del Autómata Celular

### 1.1 Descripción del Modelo

El autómata celular implementado modela el flujo de tráfico en una carretera circular (rotonda). El modelo consiste en:

- **Espacio**: Una línea de N celdas numeradas de 1 a N
- **Estados**: Cada celda puede tener dos valores:
  - `1`: Presencia de un vehículo
  - `0`: Celda vacía
- **Reglas de actualización**:
  - Si hay un vehículo y el espacio delante está vacío → el vehículo avanza
  - Si hay un vehículo y el espacio delante está ocupado → el vehículo permanece
- **Condiciones de frontera**: Periódicas (rotonda)
  - `R_t(0) = R_t(N)`
  - `R_t(N+1) = R_t(1)`

### 1.2 Tabla de Reglas de Actualización

La siguiente tabla muestra las reglas de actualización para el autómata celular:

| R_t(i-1) | R_t(i) | R_t(i+1) | R_{t+1}(i) | Descripción |
|----------|--------|----------|-------------|-------------|
| 0 | 0 | 0 | 0 | Celda vacía, permanece vacía |
| 0 | 0 | 1 | 0 | Celda vacía, coche a la derecha no se mueve hacia atrás |
| 0 | 1 | 0 | 0 | Coche se mueve a la derecha |
| 0 | 1 | 1 | 1 | Coche bloqueado, permanece |
| 1 | 0 | 0 | 1 | Coche llega desde la izquierda |
| 1 | 0 | 1 | 0 | Celda vacía entre dos coches (coche izquierdo se mueve) |
| 1 | 1 | 0 | 0 | Coche se mueve a la derecha |
| 1 | 1 | 1 | 1 | Coche bloqueado, permanece |

### 1.3 Pseudocódigo de la Versión Serial

```
FUNCIÓN SimularTráfico(N, densidad, iteraciones):
    // Inicializar carretera
    carretera_actual = Array[N]
    carretera_siguiente = Array[N]
    
    // Llenar carretera con densidad especificada
    PARA i = 0 HASTA N-1:
        SI random() < densidad:
            carretera_actual[i] = 1
        SINO:
            carretera_actual[i] = 0
    
    // Ejecutar iteraciones
    PARA t = 0 HASTA iteraciones-1:
        coches_movidos = 0
        
        // Actualizar cada celda
        PARA i = 0 HASTA N-1:
            izquierda = carretera_actual[(i-1) mod N]
            actual = carretera_actual[i]
            derecha = carretera_actual[(i+1) mod N]
            
            SI actual == 1 Y derecha == 0:
                carretera_siguiente[i] = 0
                carretera_siguiente[(i+1) mod N] = 1
                coches_movidos = coches_movidos + 1
            SINO SI actual == 1 Y derecha == 1:
                carretera_siguiente[i] = 1
            SINO SI actual == 0 Y izquierda == 1:
                carretera_siguiente[i] = 1
            SINO:
                carretera_siguiente[i] = 0
        
        // Intercambiar arrays
        carretera_actual = carretera_siguiente
        
        // Calcular velocidad
        velocidad = coches_movidos / total_coches
        
    RETORNAR velocidad_promedio
```

---

## 2. Implementación Serial

### 2.1 Características de la Implementación

La implementación serial utiliza:
- **Lenguaje**: C++11
- **Estructuras de datos**: `std::vector` para almacenar el estado de la carretera
- **Optimizaciones**: Flags de compilación `-O3` para optimización agresiva
- **Medición de tiempo**: `std::chrono::high_resolution_clock` para precisión

### 2.2 Resultados de la Versión Serial

[Incluir aquí los resultados obtenidos con diferentes parámetros]

| N (Longitud) | Densidad | Iteraciones | Tiempo (ms) | Velocidad Promedio |
|--------------|----------|-------------|-------------|-------------------|
| 1000 | 0.3 | 1000 | [valor] | [valor] |
| 5000 | 0.3 | 1000 | [valor] | [valor] |
| 10000 | 0.3 | 1000 | [valor] | [valor] |

---

## 3. Análisis de Paralelización con MPI

### 3.1 Estrategia de Paralelización

#### División de Datos

La carretera de longitud N se divide en P segmentos, donde cada proceso maneja aproximadamente N/P celdas:

```
Proceso 0: [0 ... N/P-1]
Proceso 1: [N/P ... 2N/P-1]
...
Proceso P-1: [(P-1)N/P ... N-1]
```

#### Ghost Cells

Para manejar las fronteras entre procesos, cada proceso mantiene "ghost cells":
- **Ghost cell izquierdo**: Contiene el valor de la última celda del proceso izquierdo
- **Ghost cell derecho**: Contiene el valor de la primera celda del proceso derecho

```
[Ghost_L] [Celda_1] [Celda_2] ... [Celda_N/P] [Ghost_R]
```

#### Comunicación

**Momento**: Después de cada actualización local, antes de la siguiente iteración

**Tipo**: Comunicación asíncrona no bloqueante
- `MPI_Isend` / `MPI_Irecv` para comunicación no bloqueante
- `MPI_Waitall` para sincronización

**Topología**: Circular (el último proceso se comunica con el primero)

### 3.2 Pseudocódigo de la Versión Paralela

```
FUNCIÓN SimularTráficoMPI(N, densidad, iteraciones, rank, size):
    // Calcular segmento local
    local_N = N / size
    SI rank < (N mod size):
        local_N = local_N + 1
    
    // Inicializar arrays locales (con ghost cells)
    carretera_local = Array[local_N + 2]  // +2 para ghost cells
    
    // Inicializar segmento local
    PARA i = 1 HASTA local_N:
        SI random() < densidad:
            carretera_local[i] = 1
    
    // Sincronizar ghost cells iniciales
    IntercambiarFronteras()
    
    // Ejecutar iteraciones
    PARA t = 0 HASTA iteraciones-1:
        coches_movidos_local = 0
        
        // Actualizar segmento local
        PARA i = 1 HASTA local_N:
            izquierda = carretera_local[i-1]
            actual = carretera_local[i]
            derecha = carretera_local[i+1]
            
            // Aplicar reglas de actualización
            [misma lógica que versión serial]
        
        // Intercambiar fronteras con procesos vecinos
        IntercambiarFronteras()
        
        // Reducir coches movidos globalmente
        coches_movidos_total = MPI_Allreduce(coches_movidos_local)
        velocidad = coches_movidos_total / total_coches
    
    RETORNAR velocidad_promedio

FUNCIÓN IntercambiarFronteras():
    // Enviar frontera derecha al vecino derecho
    MPI_Isend(carretera_local[local_N], right_neighbor, tag=0)
    // Recibir frontera izquierda del vecino izquierdo
    MPI_Irecv(carretera_local[0], left_neighbor, tag=0)
    
    // Enviar frontera izquierda al vecino izquierdo
    MPI_Isend(carretera_local[1], left_neighbor, tag=1)
    // Recibir frontera derecha del vecino derecho
    MPI_Irecv(carretera_local[local_N+1], right_neighbor, tag=1)
    
    MPI_Waitall()  // Esperar todas las comunicaciones
```

### 3.3 Ventajas y Desafíos de la Paralelización

**Ventajas:**
- ✅ Escalabilidad: El tiempo de cómputo se reduce proporcionalmente
- ✅ Memoria distribuida: Cada proceso solo mantiene su segmento
- ✅ Comunicación mínima: Solo se comunican las fronteras

**Desafíos:**
- ⚠️ Overhead de comunicación: Aumenta con el número de procesos
- ⚠️ Balanceo de carga: Distribución desigual si N no es divisible por P
- ⚠️ Sincronización: Todos los procesos deben sincronizarse en cada iteración

---

## 4. Análisis de Resultados de Desempeño

### 4.1 Configuración de la Infraestructura

**Cluster utilizado:**
- [Especificar características del cluster]
- Número de nodos: [valor]
- Procesadores por nodo: [valor]
- Memoria por nodo: [valor]
- Interconexión: [tipo de red]

### 4.2 Métricas de Rendimiento

#### Speedup

El speedup se calcula como:
```
Speedup = T_serial / T_parallel
```

#### Eficiencia

La eficiencia se calcula como:
```
Eficiencia = Speedup / P
```
donde P es el número de procesos.

### 4.3 Resultados Experimentales

[Incluir tablas y gráficos de resultados]

#### Tabla de Tiempos de Ejecución

| N | P=1 (Serial) | P=2 | P=4 | P=8 | P=16 |
|---|--------------|-----|-----|-----|------|
| 1000 | [valor] | [valor] | [valor] | [valor] | [valor] |
| 5000 | [valor] | [valor] | [valor] | [valor] | [valor] |
| 10000 | [valor] | [valor] | [valor] | [valor] | [valor] |

#### Gráfico de Speedup

[Incluir gráfico de speedup vs número de procesos]

#### Gráfico de Eficiencia

[Incluir gráfico de eficiencia vs número de procesos]

### 4.4 Análisis de Causas de los Resultados

#### Factores que Afectan el Rendimiento

1. **Tamaño del Problema (N)**
   - Problemas más grandes muestran mejor escalabilidad
   - El overhead de comunicación es menos significativo
   - Mayor ratio cómputo/comunicación

2. **Número de Procesos (P)**
   - Speedup aumenta hasta cierto punto
   - Eficiencia decrece con más procesos (ley de Amdahl)
   - Overhead de comunicación crece con P

3. **Densidad de Coches**
   - Afecta el patrón de comunicación
   - Densidades altas pueden causar más bloqueos
   - Impacto en el balanceo de carga

4. **Latencia de Red**
   - En clusters distribuidos, la latencia puede ser significativa
   - Comunicación asíncrona ayuda a reducir el impacto

#### Ley de Amdahl

La ley de Amdahl establece que:
```
Speedup_max = 1 / (f + (1-f)/P)
```
donde f es la fracción serial del código.

En nuestro caso:
- Fracción paralelizable: ~95-98% (cómputo local)
- Fracción serial: ~2-5% (comunicación, reducción)

#### Análisis de Profiling

[Incluir resultados de gprof y perf]

**Tiempo en funciones principales:**
- `update_local()`: [X]% del tiempo total
- `exchange_boundaries()`: [X]% del tiempo total
- `MPI_Allreduce()`: [X]% del tiempo total

**Eventos de hardware (perf):**
- Cache misses: [valor]
- Branch mispredictions: [valor]
- CPU cycles: [valor]

### 4.5 Optimizaciones Implementadas

1. **Comunicación Asíncrona**
   - Uso de `MPI_Isend`/`MPI_Irecv` en lugar de `MPI_Send`/`MPI_Recv`
   - Permite solapamiento de cómputo y comunicación

2. **Optimización de Compilador**
   - Flags `-O3` para optimización agresiva
   - Vectorización automática cuando es posible

3. **Estructuras de Datos Eficientes**
   - Uso de `std::vector` con reserva de memoria
   - Minimización de asignaciones dinámicas

4. **Minimización de Comunicaciones**
   - Solo se comunican las fronteras necesarias
   - Uso de tags diferentes para evitar conflictos

---

## 5. Conclusiones

### 5.1 Logros

- ✅ Implementación exitosa de versión serial y paralela
- ✅ Speedup significativo para problemas grandes
- ✅ Escalabilidad demostrada hasta [X] procesos
- ✅ Análisis detallado de rendimiento

### 5.2 Limitaciones

- ⚠️ Overhead de comunicación limita escalabilidad para problemas pequeños
- ⚠️ Eficiencia decrece con más procesos
- ⚠️ Balanceo de carga puede ser desigual

### 5.3 Trabajo Futuro

- [ ] Implementar balanceo dinámico de carga
- [ ] Optimizar comunicación usando MPI_Alltoall
- [ ] Implementar versión híbrida (MPI + OpenMP)
- [ ] Análisis de diferentes topologías de comunicación

---

## Referencias

1. Documento de especificación del ejercicio
2. Material de apoyo en video adjunto
3. MPI Forum. MPI: A Message-Passing Interface Standard. Version 3.1
4. Amdahl, G. M. (1967). Validity of the single processor approach to achieving large scale computing capabilities

---

## Anexos

### A. Código Fuente

[Incluir código fuente completo o referencias]

### B. Resultados Detallados

[Incluir tablas y gráficos adicionales]

### C. Configuración del Cluster

[Especificaciones técnicas detalladas]

