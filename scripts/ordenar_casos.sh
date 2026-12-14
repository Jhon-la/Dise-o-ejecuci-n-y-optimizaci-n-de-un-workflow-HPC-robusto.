#!/bin/bash
# Crea una lista de casos ordenada de mayor a menor duración estimada.
# Uso: bash scripts/ordenar_casos.sh > jobs/casos_largos_primero.txt

# Devuelve el valor de un campo: leer CAMPO FICHERO
leer() { grep "^$1=" "$2" | cut -d= -f2; }

while read -r CASO; do
    F=inputs/$CASO.in
    # Modelo medido en el punto 2: 1,47 ms por MB e iteración, más la espera
    MS=$(( $(leer MEMORY_MB "$F") * $(leer COMPUTE_ITERS "$F") * 147 / 100 + $(leer SLEEP_S "$F") * 1000 ))
    echo "$MS $CASO"
done < jobs/casos.txt | sort -k1,1nr -k2,2 | cut -d' ' -f2