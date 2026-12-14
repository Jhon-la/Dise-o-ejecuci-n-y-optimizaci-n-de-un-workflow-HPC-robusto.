#!/bin/bash
# Compara las estrategias A, B y C, con 3 repeticiones de cada una.
# Uso: bash scripts/experimento.sh
TABLA=analysis/experimentos.csv

# No mezclar mediciones nuevas con otras anteriores
if [ -e "$TABLA" ] || ls -d results/exp_* > /dev/null 2>&1; then
    echo "Ya hay experimentos guardados. No se lanza nada." >&2
    exit 1
fi
echo "estrategia,repeticion,trabajo,tiempo_s,cpu_reservada_s,validos" > "$TABLA"

# medir ESTRATEGIA REPETICION LISTA TAREAS_A_LA_VEZ CPU_POR_TAREA
medir() {
    local nombre=exp_$1_$2
    echo "--- $nombre: $(date)"

    # Enviar la campaña y esperar a que termine (--parsable devuelve solo el número)
    local trabajo
    trabajo=$(sbatch --parsable --wait --array="1-30%$4" --cpus-per-task="$5" \
              jobs/campana.sbatch "$nombre" "$3")
    sleep 10    # Dar tiempo a que sacct registre el final

    # Tiempo total: desde el envío hasta que acaba la última tarea
    local datos inicio fin cpu
    datos=$(sacct -X -n -P -j "$trabajo" --format=Submit,End,CPUTimeRAW)
    inicio=$(echo "$datos" | cut -d'|' -f1 | sort | head -1)
    fin=$(echo "$datos" | cut -d'|' -f2 | sort | tail -1)
    cpu=$(echo "$datos" | awk -F'|' '{s += $3} END {print s}')
    local tiempo=$(( $(date -d "$fin" +%s) - $(date -d "$inicio" +%s) ))

    # Validar y contar los resultados válidos
    bash scripts/validar.sh "$nombre" "$3"
    local validos
    validos=$(grep -c ',VALIDO,' "results/$nombre/validacion.csv")

    echo "$1,$2,$trabajo,$tiempo,$cpu,$validos" >> "$TABLA"
}

# Alternar A, B y C en cada repetición para repartir posibles cambios del clúster
for REP in 1 2 3; do
    medir A $REP jobs/casos.txt 10 1
    medir B $REP jobs/casos_largos_primero.txt 10 1
    medir C $REP jobs/casos_largos_primero.txt 5 2
done

echo "=== Experimentos terminados"
cat "$TABLA"