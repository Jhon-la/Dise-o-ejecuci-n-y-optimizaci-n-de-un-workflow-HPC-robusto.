#!/bin/bash
#SBATCH --job-name=caract
#SBATCH --partition=cpu
#SBATCH --ntasks=1
#SBATCH --cpus-per-task=1
#SBATCH --mem=1G
#SBATCH --time=00:10:00
#SBATCH --output=logs/caract_%j.out
#SBATCH --error=logs/caract_%j.err

# Uso: sbatch jobs/caracterizacion.sbatch case_0004
CASO=$1
export OMP_NUM_THREADS=$SLURM_CPUS_PER_TASK

# Una carpeta por caso, número de CPU y trabajo, para no sobrescribir nada
SALIDA=results/caracterizacion/${CASO}_cpu${SLURM_CPUS_PER_TASK}_${SLURM_JOB_ID}
mkdir -p "$SALIDA"

echo "Caso: $CASO  CPU: $SLURM_CPUS_PER_TASK  Nodo: $(hostname)"
./bin/hpc_workload "inputs/${CASO}.in" "$SALIDA"
CODIGO=$?
echo "Código de salida: $CODIGO"

exit $CODIGO