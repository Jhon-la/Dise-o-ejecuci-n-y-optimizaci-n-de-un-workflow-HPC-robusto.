#!/bin/bash
# Valida una campaña y reintenta solo los casos que lo necesitan.
# Uso: bash scripts/recuperar.sh NOMBRE_CAMPANA [LISTA_CASOS] [CPU_POR_TAREA] [TAREAS_A_LA_VEZ]
CAMPANA=${1:?Falta el nombre de la campaña}
CASOS=${2:-jobs/casos.txt}
CPU=${3:-1}
SIMULTANEAS=${4:-10}
DIR=results/$CAMPANA
FINAL=$DIR/estado_final.csv
HISTORIAL=$DIR/historial_reintentos.csv

# Política: intentos totales permitidos, contando el original
MAX_FALLIDO=3
MAX_INVALIDO=2

# No actuar si todavía hay tareas de campaña en la cola
if [ -n "$(squeue -h -u "$USER" -n campana)" ]; then
    echo "Hay tareas de campaña en la cola. Espera a que terminen." >&2
    exit 1
fi

# Cada intento deja un log: contarlos da el número de intentos de la tarea $1
contar_intentos() {
    grep -l "^Campaña: $CAMPANA " logs/campana_*_"$1".out 2>/dev/null | wc -l
}

# Valida, decide qué hacer con cada caso y deja en LISTA las tareas a repetir
decidir() {
    bash scripts/validar.sh "$CAMPANA" "$CASOS" || exit 1
    LISTA=""
    echo "tarea,caso,estado,motivo,intentos,decision" > "$FINAL"
    while IFS=, read -r TAREA CASO ESTADO MOTIVO; do
        INTENTOS=$(contar_intentos "$TAREA")
        MAXIMO=$MAX_FALLIDO
        if [ "$ESTADO" = "INVALIDO" ]; then MAXIMO=$MAX_INVALIDO; fi

        if [ "$ESTADO" = "VALIDO" ]; then
            DECISION=COMPLETADO
        elif [ "$INTENTOS" -lt "$MAXIMO" ]; then
            DECISION=REINTENTAR
            LISTA="$LISTA,$TAREA"
        else
            DECISION=REVISAR
        fi
        echo "$TAREA,$CASO,$ESTADO,$MOTIVO,$INTENTOS,$DECISION" >> "$FINAL"
    done < <(tail -n +2 "$DIR/validacion.csv")
    LISTA=${LISTA#,}    # Quitar la primera coma
}

decidir
RONDA=1
# El límite de rondas es una segunda protección contra bucles infinitos
while [ -n "$LISTA" ] && [ "$RONDA" -lt "$MAX_FALLIDO" ]; do
    echo "--- Ronda de reintento $RONDA: tareas $LISTA"
    grep ',REINTENTAR$' "$FINAL" | sed "s/^/$(date +%FT%T),/" >> "$HISTORIAL"
    # --wait: esperar a que terminen todas las tareas enviadas
    sbatch --wait --array="$LISTA%$SIMULTANEAS" --cpus-per-task="$CPU" \
        jobs/campana.sbatch "$CAMPANA" "$CASOS"
    decidir
    RONDA=$((RONDA + 1))
done

echo "=== Decisión final de $CAMPANA"
tail -n +2 "$FINAL" | cut -d, -f6 | sort | uniq -c
grep ',REVISAR$' "$FINAL"
echo "Detalle en $FINAL"