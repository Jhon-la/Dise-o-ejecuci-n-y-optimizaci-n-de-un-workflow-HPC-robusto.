#!/bin/bash
#SBATCH --job-name=prueba
#SBATCH --partition=cpu
#SBATCH --ntasks=1
#SBATCH --cpus-per-task=1
#SBATCH --mem=512M
#SBATCH --time=00:05:00
#SBATCH --output=logs/prueba_%j.out
#SBATCH --error=logs/prueba_%j.err

# Usar tantos hilos como CPU pedidas (si el programa usa OpenMP)
export OMP_NUM_THREADS=$SLURM_CPUS_PER_TASK

SALIDA=results/prueba/case_0001
mkdir -p "$SALIDA"

echo "Nodo: $(hostname)  Inicio: $(date)"
./bin/hpc_workload inputs/case_0001.in "$SALIDA"
CODIGO=$?
echo "Código de salida: $CODIGO  Fin: $(date)"

exit $CODIGO