# Makefile para compilación de autómata celular de tráfico
# Versión Serial y Paralela con MPI

CXX = g++
MPICXX = mpic++

# Flags de compilación
CXXFLAGS = -std=c++11 -O3 -Wall -Wextra
MPIFLAGS = -std=c++11 -O3 -Wall -Wextra

# Flags para profiling
PROFILE_FLAGS = -pg -fno-omit-frame-pointer
DEBUG_FLAGS = -g -O0 -DDEBUG

# Nombres de ejecutables
SERIAL_EXEC = cellular_automaton_serial
MPI_EXEC = cellular_automaton_mpi

# Archivos fuente
SERIAL_SRC = cellular_automaton_serial.cpp
MPI_SRC = cellular_automaton_mpi.cpp

.PHONY: all serial mpi clean profile debug help

all: serial mpi

serial: $(SERIAL_EXEC)

mpi: $(MPI_EXEC)

$(SERIAL_EXEC): $(SERIAL_SRC)
	$(CXX) $(CXXFLAGS) -o $(SERIAL_EXEC) $(SERIAL_SRC)

$(MPI_EXEC): $(MPI_SRC)
	$(MPICXX) $(MPIFLAGS) -o $(MPI_EXEC) $(MPI_SRC)

# Versión con profiling
profile-serial: $(SERIAL_SRC)
	$(CXX) $(CXXFLAGS) $(PROFILE_FLAGS) -o $(SERIAL_EXEC)_profile $(SERIAL_SRC)

profile-mpi: $(MPI_SRC)
	$(MPICXX) $(MPIFLAGS) $(PROFILE_FLAGS) -o $(MPI_EXEC)_profile $(MPI_SRC)

# Versión de debug
debug-serial: $(SERIAL_SRC)
	$(CXX) $(DEBUG_FLAGS) -o $(SERIAL_EXEC)_debug $(SERIAL_SRC)

debug-mpi: $(MPI_SRC)
	$(MPICXX) $(DEBUG_FLAGS) -o $(MPI_EXEC)_debug $(MPI_SRC)

clean:
	rm -f $(SERIAL_EXEC) $(MPI_EXEC) $(SERIAL_EXEC)_profile $(MPI_EXEC)_profile
	rm -f $(SERIAL_EXEC)_debug $(MPI_EXEC)_debug
	rm -f gmon.out *.o

help:
	@echo "Makefile para Autómata Celular de Tráfico"
	@echo ""
	@echo "Targets disponibles:"
	@echo "  all           - Compila ambas versiones (serial y mpi)"
	@echo "  serial        - Compila solo la versión serial"
	@echo "  mpi           - Compila solo la versión MPI"
	@echo "  profile-serial - Compila versión serial con profiling (gprof)"
	@echo "  profile-mpi   - Compila versión MPI con profiling"
	@echo "  debug-serial  - Compila versión serial para debug"
	@echo "  debug-mpi     - Compila versión MPI para debug"
	@echo "  clean         - Elimina archivos compilados"
	@echo "  help          - Muestra esta ayuda"

