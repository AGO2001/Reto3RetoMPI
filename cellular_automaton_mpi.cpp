#include <iostream>
#include <vector>
#include <random>
#include <chrono>
#include <iomanip>
#include <mpi.h>
#include <cstdint>
#include <fstream>

/**
 * Cellular Automaton para simulación de tráfico - Versión Paralela con MPI
 * 
 * Cambios realizados:
 * - Corregido doble conteo de movimientos (contar solo en el proceso origen)
 * - Soporte para semilla reproducible (seed) pasada como argumento
 * - Cálculo de checksum global por iteración para validación con la versión serial
 */

class TrafficCellularAutomatonMPI {
private:
    int N;              // Longitud total de la carretera
    int local_N;        // Longitud del segmento local
    int rank;           // Rango del proceso actual
    int size;           // Número total de procesos
    int num_cars;       // Número total de coches (global)
    int global_start;   // Índice global de la primera celda local (0-based)

    // Cambiado a uint8_t para reducir uso de memoria y mejorar locality
    std::vector<uint8_t> road_current;  // Estado actual (incluye ghost cells)
    std::vector<uint8_t> road_next;     // Estado siguiente

    // Ghost cells: [0] = celda izquierda, [local_N+1] = celda derecha
    int left_neighbor;   // Rango del vecino izquierdo
    int right_neighbor;  // Rango del vecino derecho

public:
    TrafficCellularAutomatonMPI(int road_length, double car_density, int rank, int size, int seed = -1) 
        : N(road_length), rank(rank), size(size) {
        
        // Calcular tamaño local
        local_N = N / size;
        int remainder = N % size;
        
        // Distribuir celdas sobrantes
        if (rank < remainder) {
            local_N++;
        }

        // Calcular global_start (offset en el arreglo global)
        int base = N / size;
        if (remainder == 0) {
            global_start = rank * base;
        } else {
            if (rank < remainder) {
                global_start = rank * (base + 1);
            } else {
                global_start = remainder * (base + 1) + (rank - remainder) * base;
            }
        }
        
        // Calcular vecinos (topología circular)
        left_neighbor = (rank == 0) ? size - 1 : rank - 1;
        right_neighbor = (rank == size - 1) ? 0 : rank + 1;
        
        // Inicializar arrays (con ghost cells)
        road_current.resize(local_N + 2, 0);
        road_next.resize(local_N + 2, 0);
        
        // Inicializar segmento local con densidad de coches
        // Generación del estado inicial en rank 0 y broadcast a todos los procesos
        std::vector<uint8_t> global_init;
        if (rank == 0) {
            std::random_device rd;
            std::mt19937 gen;
            if (seed >= 0) gen.seed(seed);
            else gen.seed(rd());
            std::uniform_real_distribution<double> dis(0.0, 1.0);

            global_init.resize(N);
            for (int g = 0; g < N; ++g) {
                global_init[g] = (dis(gen) < car_density) ? 1 : 0;
            }

            // Exportar estado inicial a fichero para comparación (si existe directorio results)
            // Crear directorio results si no existe
            std::string mkdir_cmd = std::string("mkdir -p results");
            std::system(mkdir_cmd.c_str());
            // Nombre de fichero con seed (o no_seed)
            std::string seed_tag = (seed >= 0) ? std::to_string(seed) : std::string("noseed");
            std::string fname = "results/initial_state_seed_" + seed_tag + ".txt";
            std::ofstream ofs(fname);
            if (ofs) {
                for (int g = 0; g < N; ++g) ofs << (global_init[g] ? '1' : '0');
                ofs << '\n';
                ofs.close();
            }
        } else {
            // reservar espacio para el broadcast
            global_init.resize(N);
        }

        // Broadcast del estado inicial (uint8_t)
        MPI_Bcast(global_init.data(), N, MPI_UNSIGNED_CHAR, 0, MPI_COMM_WORLD);

        // Copiar la parte correspondiente a este proceso en road_current[1..local_N]
        int local_cars = 0;
        for (int i = 1; i <= local_N; i++) {
            int gidx = global_start + (i - 1);
            uint8_t val = global_init[gidx];
            road_current[i] = val;
            if (val) local_cars++;
        }
         
        // Contar coches globales
        MPI_Allreduce(&local_cars, &num_cars, 1, MPI_INT, MPI_SUM, MPI_COMM_WORLD);
        
        // Sincronizar ghost cells iniciales
        exchange_boundaries();
    }
    
    /**
     * Intercambia las fronteras con los procesos vecinos (non-blocking)
     * Devuelve 4 requests (sendR, recvL, sendL, recvR)
     */
    void post_halo_exchange(MPI_Request requests[4]) {
        // Enviar frontera derecha al vecino derecho
        // Recibir frontera izquierda del vecino izquierdo
        MPI_Irecv(&road_current[0], 1, MPI_UNSIGNED_CHAR, left_neighbor, 0, MPI_COMM_WORLD, &requests[0]);
        MPI_Irecv(&road_current[local_N + 1], 1, MPI_UNSIGNED_CHAR, right_neighbor, 1, MPI_COMM_WORLD, &requests[1]);

        MPI_Isend(&road_current[local_N], 1, MPI_UNSIGNED_CHAR, right_neighbor, 0, MPI_COMM_WORLD, &requests[2]);
        MPI_Isend(&road_current[1], 1, MPI_UNSIGNED_CHAR, left_neighbor, 1, MPI_COMM_WORLD, &requests[3]);
    }

    /**
     * Intercambia las fronteras con los procesos vecinos
     */
    void exchange_boundaries() {
        MPI_Request requests[4];
        MPI_Status statuses[4];
        
        post_halo_exchange(requests);

        // Esperar a que todas las comunicaciones terminen
        MPI_Waitall(4, requests, statuses);
    }
    
    /**
     * Calcula un checksum local sobre las celdas locales (util para validar)
     * checksum = sum_{g} road[g] * (g+1)  (g: índice global 0-based)
     */
    uint64_t compute_local_checksum() const {
        uint64_t sum = 0ULL;
        for (int i = 1; i <= local_N; i++) {
            if (road_current[i]) {
                uint64_t g = (uint64_t)(global_start + (i - 1));
                sum += (g + 1ULL);
            }
        }
        return sum;
    }

    /**
     * Actualiza el estado local del segmento con solapamiento de comunicación
     * Retorna el número de coches que se movieron localmente
     */
    int update_local() {
        // Construir siguiente estado sin contar movimientos aún
        std::fill(road_next.begin(), road_next.end(), 0);

        MPI_Request reqs[4];
        post_halo_exchange(reqs);

        // Procesar interior que no depende de halos: i = 2 .. local_N-1
        if (local_N > 2) {
            for (int i = 2; i <= local_N - 1; i++) {
                uint8_t left = road_current[i - 1];
                uint8_t current = road_current[i];
                uint8_t right = road_current[i + 1];

                if (left == 1 && current == 0) {
                    road_next[i] = 1; // llegada desde la izquierda
                } else if (current == 1 && right == 0) {
                    road_next[i + 1] = 1;
                } else if (current == 1) {
                    if (road_next[i] == 0) road_next[i] = 1;
                }
            }
        }

        // Esperar a que terminen las comunicaciones de halo
        MPI_Waitall(4, reqs, MPI_STATUSES_IGNORE);

        // Procesar bordes locales que dependen de halos: i = 1 and i = local_N
        // i = 1
        if (local_N >= 1) {
            int i = 1;
            uint8_t left = road_current[i - 1]; // ghost
            uint8_t current = road_current[i];
            uint8_t right = (local_N >= 2) ? road_current[i + 1] : road_current[local_N + 1];

            if (left == 1 && current == 0) {
                road_next[i] = 1;
            } else if (current == 1 && right == 0) {
                if (local_N > 1) {
                    road_next[i + 1] = 1;
                } else {
                    // moves to right neighbor; represent by leaving origin 0 and rely on neighbor's ghost
                    // nothing to set here
                }
            } else if (current == 1) {
                if (road_next[i] == 0) road_next[i] = 1;
            }
        }

        // i = local_N
        if (local_N >= 2) {
            int i = local_N;
            uint8_t left = (local_N >= 2) ? road_current[i - 1] : road_current[0];
            uint8_t current = road_current[i];
            uint8_t right = road_current[i + 1]; // ghost

            if (left == 1 && current == 0) {
                road_next[i] = 1;
            } else if (current == 1 && right == 0) {
                // moves to neighbor process; origin becomes 0
                // nothing to set in local road_next for destination
            } else if (current == 1) {
                if (road_next[i] == 0) road_next[i] = 1;
            }
        }

        // Ahora contar coches que se movieron: origen local = road_current==1 y road_next==0
        int cars_moved = 0;
        for (int i = 1; i <= local_N; ++i) {
            if (road_current[i] == 1 && road_next[i] == 0) cars_moved++;
        }

        // Intercambiar arrays
        road_current.swap(road_next);

        return cars_moved;
    }
    
    /**
     * Actualiza el estado y retorna coches movidos
     */
    int update() {
        int local_cars_moved = update_local();
        // No necesitamos exchange_boundaries aquí; update_local ya espera halos
        return local_cars_moved;
    }
    
    /**
     * Calcula la velocidad promedio global
     */
    double calculate_velocity(int local_cars_moved) {
        int total_cars_moved;
        MPI_Allreduce(&local_cars_moved, &total_cars_moved, 1, MPI_INT, 
                     MPI_SUM, MPI_COMM_WORLD);
        return (num_cars > 0) ? (double)total_cars_moved / num_cars : 0.0;
    }
    
    /**
     * Ejecuta la simulación por un número de iteraciones
     */
    void simulate(int iterations, bool verbose = false, bool print_checksums = false) {
        if (rank == 0) {
            std::cout << "=== Simulación Paralela de Autómata Celular de Tráfico ===" << std::endl;
            std::cout << "Longitud de carretera: " << N << std::endl;
            std::cout << "Número de procesos: " << size << std::endl;
            std::cout << "Número de coches: " << num_cars << std::endl;
            std::cout << "Densidad: " << std::fixed << std::setprecision(2) 
                      << (double)num_cars / N << std::endl;
            std::cout << "Iteraciones: " << iterations << std::endl;
            std::cout << std::endl;
        }
        
        MPI_Barrier(MPI_COMM_WORLD);
        double start_time = MPI_Wtime();
        
        double total_velocity = 0.0;
        for (int t = 0; t < iterations; t++) {
            int local_cars_moved = update();
            double velocity = calculate_velocity(local_cars_moved);
            
            // Calcular checksum global y mostrar (útil para validar con versión serial)
            uint64_t local_checksum = compute_local_checksum();
            uint64_t global_checksum = 0ULL;
            MPI_Allreduce(&local_checksum, &global_checksum, 1, MPI_UNSIGNED_LONG_LONG, MPI_SUM, MPI_COMM_WORLD);

            if (rank == 0) {
                total_velocity += velocity;
                if (print_checksums || (verbose && (t < 10 || t % (iterations / 10) == 0))) {
                    std::cout << "Iteración " << t << ": Velocidad = " 
                              << std::fixed << std::setprecision(4) << velocity
                              << ", checksum=" << global_checksum << std::endl;
                }
            }
        }
        
        MPI_Barrier(MPI_COMM_WORLD);
        double end_time = MPI_Wtime();
        double duration = (end_time - start_time) * 1000.0;  // Convertir a ms
        
        if (rank == 0) {
            double avg_velocity = total_velocity / iterations;
            
            std::cout << "\n=== Resultados ===" << std::endl;
            std::cout << "Velocidad promedio: " << std::fixed << std::setprecision(4) 
                      << avg_velocity << std::endl;
            std::cout << "Tiempo de ejecución: " << std::fixed << std::setprecision(2)
                      << duration << " ms" << std::endl;
            std::cout << "Tiempo por iteración: " << std::fixed << std::setprecision(4)
                      << duration / iterations << " ms" << std::endl;
        }
    }
    
    int get_num_cars() const { return num_cars; }
    int get_road_length() const { return N; }
    int get_local_length() const { return local_N; }
};

int main(int argc, char* argv[]) {
    MPI_Init(&argc, &argv);
    
    int rank, size;
    MPI_Comm_rank(MPI_COMM_WORLD, &rank);
    MPI_Comm_size(MPI_COMM_WORLD, &size);
    
    // Parámetros por defecto
    int N = 1000;           // Longitud de la carretera
    double density = 0.3;   // Densidad de coches (30%)
    int iterations = 1000;  // Número de iteraciones
    int seed = -1;
    bool verbose = false;
    bool print_checksums = false;
    
    // Parsear argumentos de línea de comandos
    if (argc > 1) N = std::stoi(argv[1]);
    if (argc > 2) density = std::stod(argv[2]);
    if (argc > 3) iterations = std::stoi(argv[3]);
    if (argc > 4) {
        // cuarto argumento puede ser semilla o '-v' o '-c'
        std::string a4 = argv[4];
        if (a4 == "-v") verbose = true;
        else if (a4 == "-c" || a4 == "--checksums") print_checksums = true;
        else seed = std::stoi(a4);
    }
    if (argc > 5) {
        std::string a5 = argv[5];
        if (a5 == "-v") verbose = true;
        if (a5 == "-c" || a5 == "--checksums") print_checksums = true;
    }
    if (argc > 6 && std::string(argv[6]) == "-v") verbose = true;
    
    // Crear y ejecutar simulación
    TrafficCellularAutomatonMPI automaton(N, density, rank, size, seed);
    
    automaton.simulate(iterations, verbose, print_checksums);
    
    MPI_Finalize();
    return 0;
}

