#!/bin/bash
# Workflow completo con la estrategia final (C): ordenar, lanzar, validar y recuperar.
# Uso: bash scripts/workflow.sh NOMBRE_CAMPANA
CAMPANA=${1:?Falta el nombre de la campaña}

# Configuración elegida en el punto 6
CASOS=jobs/casos_largos_primero.txt
CPU=2
SIMULTANEAS=5

# No repetir una campaña que ya existe: para continuarla, usar recuperar.sh
if [ -e "results/$CAMPANA" ]; then
    echo "results/$CAMPANA ya existe. Para continuarla:" >&2
    echo "  bash scripts/recuperar.sh $CAMPANA $CASOS $CPU $SIMULTANEAS" >&2
    exit 1
fi

INICIO=$(date +%s)
echo "=== Workflow $CAMPANA: inicio $(date)"

# 1. Preparar: ordenar los casos de más largo a más corto
bash scripts/ordenar_casos.sh > "$CASOS"
N=$(wc -l < "$CASOS")

# 2. Ejecutar la primera pasada y esperar a que termine
echo "--- Primera pasada: $N casos, $SIMULTANEAS a la vez con $CPU CPU cada uno"
sbatch --wait --array="1-$N%$SIMULTANEAS" --cpus-per-task="$CPU" \
       jobs/campana.sbatch "$CAMPANA" "$CASOS"

# 3. Validar y reintentar solo lo necesario
bash scripts/recuperar.sh "$CAMPANA" "$CASOS" "$CPU" "$SIMULTANEAS"

FIN=$(date +%s)
echo "=== Workflow $CAMPANA: fin $(date)  Duración: $((FIN - INICIO)) s"