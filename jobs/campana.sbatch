#!/bin/bash
#SBATCH --job-name=campana
#SBATCH --partition=cpu
#SBATCH --ntasks=1
#SBATCH --cpus-per-task=1
#SBATCH --mem=1G
#SBATCH --time=00:05:00
#SBATCH --array=1-30%10
#SBATCH --output=logs/campana_%A_%a.out
#SBATCH --error=logs/campana_%A_%a.err

# Uso: sbatch jobs/campana.sbatch NOMBRE_CAMPANA
CAMPANA=${1:?Falta el nombre de la campaña}
LISTA=${2:-jobs/casos.txt}
export OMP_NUM_THREADS=$SLURM_CPUS_PER_TASK

# Leer el caso que corresponde a esta tarea
CASO=$(sed -n "${SLURM_ARRAY_TASK_ID}p" "$LISTA")
if [ -z "$CASO" ]; then
    echo "No hay ningún caso en la línea $SLURM_ARRAY_TASK_ID" >&2
    exit 2
fi

SALIDA=results/$CAMPANA/$CASO
mkdir -p "$SALIDA"

# Si es un reintento, apartar los ficheros del intento anterior
for F in result.txt codigo_salida.txt; do
    if [ -f "$SALIDA/$F" ]; then
        mv "$SALIDA/$F" "$SALIDA/anterior_a_${SLURM_JOB_ID}_$F"
    fi
done

echo "Campaña: $CAMPANA  Caso: $CASO  Nodo: $(hostname)  Inicio: $(date)"
./bin/hpc_workload "inputs/${CASO}.in" "$SALIDA"
CODIGO=$?
echo "$CODIGO" > "$SALIDA/codigo_salida.txt"
echo "Código de salida: $CODIGO  Fin: $(date)"

exit $CODIGO