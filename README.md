# Workflow HPC para una campaña de cálculos en el clúster C3

Trabajo Práctico 1 de Computación Científica y de Altas Prestaciones.

Este proyecto ejecuta con SLURM los 30 casos de `hpc_workload`. Valida cada resultado, reintenta solo los casos que lo necesitan y deja registro de todo.

**Pregunta principal:** ¿cómo reducir el tiempo total de la campaña sin usar más de 10 CPU a la vez?

**Estrategia final (C):** lanzar primero los casos más largos, con 5 tareas a la vez y 2 CPU por tarea. Con ella, la primera pasada tarda 65 s, frente a 114 s con el orden original y 1 CPU por tarea.

## Requisitos

- Acceso al clúster C3, con SLURM, en la partición `cpu`.
- Bash y Python 3 con matplotlib, solo para las gráficas.
- El material del proyecto en `/share/hpc_practicas/trabajo1_hpc`.

Todos los comandos se ejecutan **desde la carpeta raíz del proyecto**. Los cálculos se envían siempre con `sbatch`. En el nodo de login solo se ejecutan tareas ligeras: preparar listas, validar y dibujar.

## Estructura

```text
bin/hpc_workload                 copia del ejecutable proporcionado, sin modificar
inputs/case_XXXX.in              los 30 casos de entrada, copiados sin cambios
jobs/casos.txt                   lista de casos en el orden original
jobs/casos_largos_primero.txt    lista ordenada de mayor a menor duración estimada
jobs/campana.sbatch              job array: cada tarea ejecuta un caso
jobs/prueba.sbatch               primera prueba con un solo caso
jobs/caracterizacion.sbatch      mediciones de un caso con N CPU
scripts/workflow.sh              workflow completo: ordenar, lanzar, validar y recuperar
scripts/validar.sh               clasifica cada caso como VALIDO, FALLIDO, INVALIDO o INCOMPLETO
scripts/recuperar.sh             reintenta solo lo necesario, con límite de intentos
scripts/ordenar_casos.sh         ordena los casos por duración estimada
scripts/experimento.sh           compara las estrategias A, B y C (3 repeticiones)
analysis/graficas.py             exporta los datos de sacct y dibuja las figuras
analysis/experimentos.csv        tiempos y CPU de las 9 campañas de comparación
analysis/tareas.csv              inicio, fin y resultado de cada tarea dibujada
analysis/fig*.png                figuras del informe
results/<campaña>/<caso>/        result.txt y codigo_salida.txt de cada caso
results/<campaña>/*.csv          validación, decisión final e historial de reintentos
logs/campana_<trabajo>_<tarea>   salida (.out) y errores (.err) de cada intento
```

Campañas guardadas en `results/`:

| Carpeta | Qué es |
|---|---|
| `prueba`, `caracterizacion` | Primera prueba y mediciones de tiempo y recursos |
| `piloto` | Prueba con los 12 primeros casos |
| `campana1` | Primera campaña completa (estrategia A) y su recuperación |
| `exp_A_1` … `exp_C_3` | Experimentos de comparación, solo primera pasada |
| `final` | Campaña final con la estrategia C, incluida la recuperación |

## Reproducir el experimento principal

### 1. Preparar el proyecto (solo la primera vez)

```bash
mkdir -p bin inputs jobs scripts logs results analysis
cp /share/hpc_practicas/trabajo1_hpc/hpc_workload bin/
cp /share/hpc_practicas/trabajo1_hpc/inputs/*.in inputs/
chmod u+x bin/hpc_workload        # el original no tiene permiso de ejecución
basename -s .in inputs/*.in > jobs/casos.txt
```

### 2. Ejecutar la campaña final

```bash
nohup bash scripts/workflow.sh NOMBRE > logs/workflow_NOMBRE.log 2>&1 &
cat logs/workflow_NOMBRE.log      # consultar el avance
```

`NOMBRE` debe ser nuevo. El script se niega a sobrescribir una campaña que ya existe. Tarda unos 3 minutos y hace lo siguiente:

1. Ordena los casos de más largo a más corto.
2. Lanza un job array de 30 tareas, con 5 a la vez y 2 CPU, 1 GB y 5 minutos como máximo por tarea.
3. Valida, reintenta lo necesario y escribe la decisión final.

**Resultado esperado:** 24 casos `COMPLETADO` y 6 en `REVISAR`. Estos últimos son los casos 11, 23 y 30, inválidos tras 2 intentos, y los casos 14, 25 y 28, que fallan con código 75 en los 3 intentos.

Si el workflow se interrumpe, se continúa sin repetir lo que ya es válido:

```bash
bash scripts/recuperar.sh NOMBRE jobs/casos_largos_primero.txt 2 5
```

### 3. Repetir la comparación de estrategias (opcional, unos 20 minutos)

```bash
nohup bash scripts/experimento.sh > logs/experimento.log 2>&1 &
python3 analysis/graficas.py
```

`experimento.sh` no se ejecuta si ya hay experimentos guardados, para no mezclar mediciones. Para repetirlo, hazlo en una copia limpia del proyecto (pasos 1 y 2). `graficas.py` reutiliza `analysis/tareas.csv` si existe. Bórralo para volver a leer los datos de `sacct`. Este script lee los trabajos de `exp_A_1`, `exp_B_1` y `exp_C_1` y de `logs/workflow_final.log`, así que espera que la campaña final se llame `final`.

## Cómo se valida un resultado

Que SLURM indique `COMPLETED` no basta. `scripts/validar.sh` comprueba cada caso en este orden:

1. Existe `codigo_salida.txt`. Si no existe, el caso es `INCOMPLETO`, por ejemplo porque SLURM cortó la tarea.
2. El código de salida es 0. Si no lo es, el caso es `FALLIDO`.
3. `result.txt` existe y no está vacío.
4. `ID`, `MEMORY_MB`, `COMPUTE_ITERS` e `IO_MB` coinciden con el fichero de entrada.
5. `STATUS=OK`.
6. `CHECKSUM` es un número (no vacío, `nan` ni `inf`).

Si falla cualquiera de las comprobaciones 3 a 6, el caso es `INVALIDO`. La validación no usa el campo `FAIL_MODE` de las entradas: decide solo con lo que produjo cada ejecución.

## Política de reintentos

| Estado | Intentos máximos (incluido el original) | Al agotarlos |
|---|---|---|
| `FALLIDO` o `INCOMPLETO` | 3 | `REVISAR` |
| `INVALIDO` | 2 | `REVISAR` |
| `VALIDO` | 1, nunca se repite | `COMPLETADO` |

Los intentos se cuentan por los logs de cada campaña, así que el recuento se mantiene si el proceso se interrumpe. Antes de cada reintento se conservan los ficheros anteriores como `anterior_a_<trabajo>_*`. No se borra la carpeta del caso: el programa guarda en ella su propio estado entre intentos.

## Resultados principales

Primera pasada de 30 casos, máximo 10 CPU a la vez, 3 repeticiones por estrategia, en el nodo `cpu01`, el 2026-12-08:

| Estrategia | Tiempo medio | CPU reservada | Válidos por minuto |
|---|---|---|---|
| A: orden original, 10 × 1 CPU | 114 s | 601 CPU·s | 10,5 |
| B: largos primero, 10 × 1 CPU | 91 s | 600 CPU·s | 13,2 |
| C: largos primero, 5 × 2 CPU | 65 s | 638 CPU·s | 18,5 |

Campaña final, el 2026-12-11: 174 s en total con recuperación, 950 CPU·s, 24 casos válidos y 6 a revisar. El análisis completo está en el informe.
