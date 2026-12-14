#!/bin/bash
# Valida los resultados de una campaña terminada.
# Uso: bash scripts/validar.sh NOMBRE_CAMPANA
CAMPANA=${1:?Falta el nombre de la campaña}
LISTA=${2:-jobs/casos.txt}
DIR=results/$CAMPANA
INFORME=$DIR/validacion.csv

if [ ! -d "$DIR" ]; then
    echo "No existe $DIR" >&2
    exit 1
fi

# Devuelve el valor de un campo: leer CAMPO FICHERO
leer() { grep "^$1=" "$2" | cut -d= -f2; }

# Decide ESTADO y MOTIVO del caso $1
validar_caso() {
    local entrada=inputs/$1.in
    local res=$DIR/$1/result.txt
    local cod=$DIR/$1/codigo_salida.txt

    # 1. ¿Terminó el programa y con código 0?
    ESTADO=INCOMPLETO
    if [ ! -f "$cod" ]; then MOTIVO="sin codigo de salida"; return; fi
    ESTADO=FALLIDO
    if [ "$(cat "$cod")" != "0" ]; then MOTIVO="codigo $(cat "$cod")"; return; fi

    # 2. ¿Hay resultado?
    ESTADO=INVALIDO
    if [ ! -s "$res" ]; then MOTIVO="falta result.txt"; return; fi

    # 3. ¿Corresponde a su entrada?
    for campo in ID MEMORY_MB COMPUTE_ITERS IO_MB; do
        if [ "$(leer $campo "$res")" != "$(leer $campo "$entrada")" ]; then
            MOTIVO="$campo no coincide"; return
        fi
    done

    # 4. ¿El programa lo da por bueno?
    if [ "$(leer STATUS "$res")" != "OK" ]; then
        MOTIVO="STATUS=$(leer STATUS "$res")"; return
    fi

    # 5. ¿El checksum es un número? (descarta vacío, nan e inf)
    if ! [[ "$(leer CHECKSUM "$res")" =~ ^-?[0-9]+(\.[0-9]+)?$ ]]; then
        MOTIVO="CHECKSUM incorrecto"; return
    fi

    ESTADO=VALIDO
    MOTIVO="-"
}

# Recorrer todos los casos y guardar el veredicto de cada uno
echo "tarea,caso,estado,motivo" > "$INFORME"
TAREA=0
while read -r CASO; do
    TAREA=$((TAREA + 1))
    validar_caso "$CASO"
    echo "$TAREA,$CASO,$ESTADO,$MOTIVO" >> "$INFORME"
done < "$LISTA"

echo "Resumen de $CAMPANA:"
tail -n +2 "$INFORME" | cut -d, -f3 | sort | uniq -c
echo "Detalle en $INFORME"