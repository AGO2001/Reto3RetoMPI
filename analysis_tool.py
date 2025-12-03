#!/usr/bin/env python3
"""
Herramienta de análisis de resultados de rendimiento
Genera gráficos y análisis estadístico de los resultados
"""

import pandas as pd
import matplotlib.pyplot as plt
import numpy as np
import sys
import os
from pathlib import Path

def load_results(results_file):
    """Carga los resultados desde un archivo CSV"""
    try:
        df = pd.read_csv(results_file)
        return df
    except FileNotFoundError:
        print(f"Error: No se encontró el archivo {results_file}")
        sys.exit(1)

def analyze_speedup(df):
    """Calcula speedup y eficiencia"""
    analysis = []
    
    for road_length in df['road_length'].unique():
        for density in df['density'].unique():
            # Obtener tiempo serial
            serial_time = df[(df['road_length'] == road_length) & 
                            (df['density'] == density) & 
                            (df['version'] == 'serial')]['time_ms'].values
            
            if len(serial_time) == 0:
                continue
                
            serial_time = serial_time[0]
            
            # Obtener tiempos paralelos
            mpi_data = df[(df['road_length'] == road_length) & 
                         (df['density'] == density) & 
                         (df['version'] == 'mpi')]
            
            for _, row in mpi_data.iterrows():
                processes = row['processes']
                parallel_time = row['time_ms']
                
                speedup = serial_time / parallel_time
                efficiency = speedup / processes
                
                analysis.append({
                    'road_length': road_length,
                    'density': density,
                    'processes': processes,
                    'serial_time': serial_time,
                    'parallel_time': parallel_time,
                    'speedup': speedup,
                    'efficiency': efficiency
                })
    
    return pd.DataFrame(analysis)

def plot_speedup(df_analysis):
    """Genera gráfico de speedup"""
    fig, axes = plt.subplots(1, 2, figsize=(14, 6))
    
    # Gráfico 1: Speedup vs Número de Procesos
    for road_length in df_analysis['road_length'].unique():
        data = df_analysis[df_analysis['road_length'] == road_length]
        if len(data) > 0:
            axes[0].plot(data['processes'], data['speedup'], 
                        marker='o', label=f'N={road_length}')
    
    # Línea ideal (speedup = procesos)
    max_procs = df_analysis['processes'].max()
    axes[0].plot([1, max_procs], [1, max_procs], 'k--', 
                label='Ideal', alpha=0.5)
    
    axes[0].set_xlabel('Número de Procesos')
    axes[0].set_ylabel('Speedup')
    axes[0].set_title('Speedup vs Número de Procesos')
    axes[0].legend()
    axes[0].grid(True, alpha=0.3)
    
    # Gráfico 2: Eficiencia vs Número de Procesos
    for road_length in df_analysis['road_length'].unique():
        data = df_analysis[df_analysis['road_length'] == road_length]
        if len(data) > 0:
            axes[1].plot(data['processes'], data['efficiency'], 
                        marker='s', label=f'N={road_length}')
    
    axes[1].axhline(y=1.0, color='k', linestyle='--', alpha=0.5, label='Ideal')
    axes[1].set_xlabel('Número de Procesos')
    axes[1].set_ylabel('Eficiencia')
    axes[1].set_title('Eficiencia vs Número de Procesos')
    axes[1].legend()
    axes[1].grid(True, alpha=0.3)
    
    plt.tight_layout()
    plt.savefig('results/speedup_analysis.png', dpi=300)
    print("Gráfico guardado en: results/speedup_analysis.png")

def plot_scalability(df_analysis):
    """Genera gráfico de escalabilidad"""
    fig, axes = plt.subplots(1, 2, figsize=(14, 6))
    
    # Gráfico 1: Tiempo vs Tamaño del Problema
    for processes in sorted(df_analysis['processes'].unique()):
        data = df_analysis[df_analysis['processes'] == processes]
        if len(data) > 0:
            axes[0].loglog(data['road_length'], data['parallel_time'], 
                          marker='o', label=f'P={processes}')
    
    # Tiempo serial
    serial_data = df_analysis.groupby('road_length')['serial_time'].first()
    axes[0].loglog(serial_data.index, serial_data.values, 
                  marker='s', label='Serial', linestyle='--')
    
    axes[0].set_xlabel('Longitud de Carretera (N)')
    axes[0].set_ylabel('Tiempo (ms)')
    axes[0].set_title('Escalabilidad: Tiempo vs Tamaño del Problema')
    axes[0].legend()
    axes[0].grid(True, alpha=0.3)
    
    # Gráfico 2: Speedup vs Tamaño del Problema
    for processes in sorted(df_analysis['processes'].unique()):
        data = df_analysis[df_analysis['processes'] == processes]
        if len(data) > 0:
            axes[1].plot(data['road_length'], data['speedup'], 
                        marker='o', label=f'P={processes}')
    
    axes[1].set_xlabel('Longitud de Carretera (N)')
    axes[1].set_ylabel('Speedup')
    axes[1].set_title('Speedup vs Tamaño del Problema')
    axes[1].legend()
    axes[1].grid(True, alpha=0.3)
    
    plt.tight_layout()
    plt.savefig('results/scalability_analysis.png', dpi=300)
    print("Gráfico guardado en: results/scalability_analysis.png")

def generate_report(df, df_analysis):
    """Genera un reporte de texto con el análisis"""
    report_file = 'results/performance_report.txt'
    
    with open(report_file, 'w') as f:
        f.write("=" * 70 + "\n")
        f.write("REPORTE DE ANÁLISIS DE RENDIMIENTO\n")
        f.write("Autómata Celular de Tráfico - Versión Serial vs MPI\n")
        f.write("=" * 70 + "\n\n")
        
        f.write("RESUMEN DE RESULTADOS\n")
        f.write("-" * 70 + "\n\n")
        
        f.write("Speedup y Eficiencia:\n")
        f.write(df_analysis.to_string(index=False))
        f.write("\n\n")
        
        f.write("ESTADÍSTICAS POR CONFIGURACIÓN\n")
        f.write("-" * 70 + "\n\n")
        
        for road_length in sorted(df_analysis['road_length'].unique()):
            f.write(f"Longitud de carretera: {road_length}\n")
            data = df_analysis[df_analysis['road_length'] == road_length]
            
            for processes in sorted(data['processes'].unique()):
                proc_data = data[data['processes'] == processes]
                if len(proc_data) > 0:
                    row = proc_data.iloc[0]
                    f.write(f"  Procesos: {processes}\n")
                    f.write(f"    Speedup: {row['speedup']:.2f}x\n")
                    f.write(f"    Eficiencia: {row['efficiency']:.2%}\n")
                    f.write(f"    Tiempo serial: {row['serial_time']:.2f} ms\n")
                    f.write(f"    Tiempo paralelo: {row['parallel_time']:.2f} ms\n")
            f.write("\n")
        
        f.write("CONCLUSIONES\n")
        f.write("-" * 70 + "\n")
        f.write("1. El speedup aumenta con el tamaño del problema\n")
        f.write("2. La eficiencia generalmente decrece con más procesos (ley de Amdahl)\n")
        f.write("3. Para problemas grandes, la paralelización es más efectiva\n")
        f.write("4. El overhead de comunicación limita la escalabilidad\n")
    
    print(f"Reporte guardado en: {report_file}")

def main():
    if len(sys.argv) < 2:
        # Buscar el archivo de resultados más reciente
        results_dir = Path('results')
        if results_dir.exists():
            result_files = list(results_dir.glob('performance_*.txt'))
            if result_files:
                results_file = max(result_files, key=os.path.getctime)
                print(f"Usando archivo más reciente: {results_file}")
            else:
                print("Error: No se encontraron archivos de resultados")
                print("Ejecute primero: ./run_tests.sh")
                sys.exit(1)
        else:
            print("Error: No existe el directorio 'results'")
            print("Ejecute primero: ./run_tests.sh")
            sys.exit(1)
    else:
        results_file = sys.argv[1]
    
    print("Cargando resultados...")
    df = load_results(results_file)
    
    print("Analizando speedup y eficiencia...")
    df_analysis = analyze_speedup(df)
    
    print("Generando gráficos...")
    plot_speedup(df_analysis)
    plot_scalability(df_analysis)
    
    print("Generando reporte...")
    generate_report(df, df_analysis)
    
    print("\nAnálisis completado!")

if __name__ == '__main__':
    main()

