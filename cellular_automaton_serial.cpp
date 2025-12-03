#include <iostream>
#include <vector>
#include <random>
#include <chrono>
#include <iomanip>
#include <fstream>
#include <cstdint>

/**
 * Cellular Automaton para simulación de tráfico
 * 
 * Reglas:
 * - Si el espacio delante está vacío, el coche avanza
 * - Si no, se queda en su posición
 * - Condiciones de frontera periódicas (rotonda)
 */

class TrafficCellularAutomaton {
private:
    int N;  // Longitud de la carretera
    std::vector<int> road_current;  // Estado actual
    std::vector<int> road_next;     // Estado siguiente
    int num_cars;  // Número total de coches
    
public:
    TrafficCellularAutomaton(int road_length, double car_density, int seed = -1) 
        : N(road_length), road_current(N, 0), road_next(N, 0) {
        
        // Inicializar carretera con densidad de coches especificada
        std::random_device rd;
        std::mt19937 gen;
        if (seed >= 0) gen.seed(seed);
        else gen.seed(rd());
        std::uniform_real_distribution<double> dis(0.0, 1.0);
        
        num_cars = 0;
        for (int i = 0; i < N; i++) {
            if (dis(gen) < car_density) {
                road_current[i] = 1;
                num_cars++;
            } else {
                road_current[i] = 0;
            }
        }
        
        // Si se proporcionó semilla, exportar estado inicial para validación
        if (seed >= 0) {
            std::string mkdir_cmd = std::string("mkdir -p results");
            std::system(mkdir_cmd.c_str());
            std::string fname = "results/initial_state_seed_" + std::to_string(seed) + ".txt";
            std::ofstream ofs(fname);
            if (ofs) {
                for (int i = 0; i < N; ++i) ofs << (road_current[i] ? '1' : '0');
                ofs << '\n';
                ofs.close();
            }
        }
        
        // Asegurar al menos un coche
        if (num_cars == 0) {
            road_current[0] = 1;
            num_cars = 1;
        }
    }
    
    /**
     * Actualiza el estado de la carretera según las reglas del autómata
     * Retorna el número de coches que se movieron
     */
    int update() {
        int cars_moved = 0;
        
        // Aplicar reglas de actualización
        for (int i = 0; i < N; i++) {
            int left = (i == 0) ? road_current[N-1] : road_current[i-1];
            int current = road_current[i];
            int right = (i == N-1) ? road_current[0] : road_current[i+1];
            
            // Regla: si hay un coche y el espacio delante está vacío, se mueve
            if (current == 1 && right == 0) {
                road_next[i] = 0;  // El coche se va
                road_next[(i + 1) % N] = 1;  // Llega a la siguiente celda
                cars_moved++;
            } else if (current == 1 && right == 1) {
                road_next[i] = 1;  // El coche se queda
            } else if (current == 0 && left == 1) {
                // Un coche llegó aquí desde la izquierda (ya contado)
                road_next[i] = 1;
            } else {
                road_next[i] = 0;
            }
        }
        
        // Intercambiar arrays
        road_current.swap(road_next);
        
        return cars_moved;
    }
    
    /**
     * Calcula la velocidad promedio (coches que se movieron / total de coches)
     */
    double calculate_velocity(int cars_moved) {
        return (num_cars > 0) ? (double)cars_moved / num_cars : 0.0;
    }

    /**
     * Calcula checksum (misma fórmula que versión MPI)
     */
    uint64_t compute_checksum() const {
        uint64_t sum = 0ULL;
        for (int i = 0; i < N; ++i) {
            if (road_current[i]) sum += (uint64_t)(i + 1);
        }
        return sum;
    }
    
    /**
     * Ejecuta la simulación por un número de iteraciones
     */
    void simulate(int iterations, bool verbose = false, bool print_checksums = false) {
        std::cout << "=== Simulación Serial de Autómata Celular de Tráfico ===" << std::endl;
        std::cout << "Longitud de carretera: " << N << std::endl;
        std::cout << "Número de coches: " << num_cars << std::endl;
        std::cout << "Densidad: " << std::fixed << std::setprecision(2) 
                  << (double)num_cars / N << std::endl;
        std::cout << "Iteraciones: " << iterations << std::endl;
        std::cout << std::endl;
        
        auto start_time = std::chrono::high_resolution_clock::now();
        
        double total_velocity = 0.0;
        for (int t = 0; t < iterations; t++) {
            int cars_moved = update();
            double velocity = calculate_velocity(cars_moved);
            total_velocity += velocity;

            uint64_t checksum = compute_checksum();

            // Print per-iteration info when verbose or when user requests checksums
            if (print_checksums || (verbose && (t < 10 || t % (iterations / 10) == 0))) {
                std::cout << "Iteración " << t << ": Velocidad = " 
                          << std::fixed << std::setprecision(4) << velocity
                          << ", checksum=" << checksum << std::endl;
            }
        }
        
        auto end_time = std::chrono::high_resolution_clock::now();
        auto duration = std::chrono::duration_cast<std::chrono::milliseconds>(
            end_time - start_time).count();
        
        double avg_velocity = total_velocity / iterations;
        
        std::cout << "\n=== Resultados ===" << std::endl;
        std::cout << "Velocidad promedio: " << std::fixed << std::setprecision(4) 
                  << avg_velocity << std::endl;
        std::cout << "Tiempo de ejecución: " << duration << " ms" << std::endl;
        std::cout << "Tiempo por iteración: " << std::fixed << std::setprecision(4)
                  << (double)duration / iterations << " ms" << std::endl;
    }
    
    /**
     * Imprime el estado actual de la carretera (útil para debugging)
     */
    void print_road(int max_display = 50) {
        int display = (N < max_display) ? N : max_display;
        for (int i = 0; i < display; i++) {
            std::cout << (road_current[i] == 1 ? "█" : "░");
        }
        if (N > max_display) std::cout << "...";
        std::cout << std::endl;
    }
    
    int get_num_cars() const { return num_cars; }
    int get_road_length() const { return N; }
};

int main(int argc, char* argv[]) {
    // Parámetros por defecto
    int N = 1000;           // Longitud de la carretera
    double density = 0.3;   // Densidad de coches (30%)
    int iterations = 1000;  // Número de iteraciones
    bool verbose = false;
    int seed = -1;
    bool print_checksums = false;
    
    // Parsear argumentos de línea de comandos
    if (argc > 1) N = std::stoi(argv[1]);
    if (argc > 2) density = std::stod(argv[2]);
    if (argc > 3) iterations = std::stoi(argv[3]);
    if (argc > 4) {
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
    TrafficCellularAutomaton automaton(N, density, seed);
    
    if (verbose) {
        std::cout << "Estado inicial:" << std::endl;
        automaton.print_road();
        std::cout << std::endl;
    }
    
    automaton.simulate(iterations, verbose, print_checksums);
    
    if (verbose) {
        std::cout << "\nEstado final:" << std::endl;
        automaton.print_road();
    }
    
    return 0;
}

