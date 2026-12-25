#!/usr/bin/env bash
# =============================================================================
# lanzador_tareas.sh - Deber 8 - Sistemas Operativos - EPN
# -----------------------------------------------------------------------------
# Lanza cada orden de una lista como un proceso hijo, las ejecuta en paralelo,
# espera su finalizacion, registra su codigo de salida y duracion, e imprime
# un veredicto.
#
# Codigo de salida:
#   0: Todas las tareas terminaron correctamente.
#   1: Una o mas tareas terminaron con error.
#   2: Existe un error de uso.
#
# Uso: ./lanzador_tareas.sh tareas_linux.txt
#
# Integrante 1: Dilan Agila
# Integrante 2: Emily Jurado
# =============================================================================
ARCHIVO="${1:-}"

echo "== 1 - Lista de tareas =="

if [ -z "$ARCHIVO" ] || [ ! -r "$ARCHIVO" ]; then
    echo "Uso: $0 <archivo de tareas>" >&2
    exit 2
fi

TAREAS=()

while IFS= read -r linea || [ -n "$linea" ]; do
    case "$linea" in
        ''|\#*) continue ;;
    esac
    TAREAS+=("$linea")
done < "$ARCHIVO"

echo "Tareas leidas: ${#TAREAS[@]}"

if [ "${#TAREAS[@]}" -eq 0 ]; then
    echo "La lista esta vacia."
    exit 2
fi

echo
echo "== 2 - Lanzamiento de tareas =="

PIDS=()
INICIO=()
declare -A INDICE

for i in "${!TAREAS[@]}"; do
    INICIO[$i]=$(date +%s.%N)
    bash -c "${TAREAS[$i]}" &
    PIDS[$i]=$!
    INDICE[${PIDS[$i]}]=$i

    printf '[%d] PID %s PPID %s %s\n' \
        "$((i+1))" "${PIDS[$i]}" "$$" "${TAREAS[$i]}"
done

echo
echo "== 3 - Espera y codigos de salida =="

CODIGOS=()
DURACION=()

for ((j=0; j<${#TAREAS[@]}; j++)); do
    unset TERMINO

    if wait -n -p TERMINO; then
        codigo=0
    else
        codigo=$?
    fi

    i=${INDICE[$TERMINO]}
    fin=$(date +%s.%N)

    duracion=$(awk -v f="$fin" -v ini="${INICIO[$i]}" \
        'BEGIN {printf "%.1f", f-ini}')

    CODIGOS[$i]=$codigo
    DURACION[$i]=$duracion

    printf '[%d] PID %s termino con codigo %s\n' \
        "$((i+1))" "$TERMINO" "$codigo"
done

echo
echo "== 4 - Resumen =="

printf '%-5s %-10s %-8s %-12s %s\n' \
    "N" "PID" "CODIGO" "DURACION" "TAREA"

fallos=0

for i in "${!TAREAS[@]}"; do
    printf '%-5s %-10s %-8s %-12s %s\n' \
        "$((i+1))" "${PIDS[$i]}" "${CODIGOS[$i]}" \
        "${DURACION[$i]} s" "${TAREAS[$i]}"

    if [ "${CODIGOS[$i]}" -ne 0 ]; then
        ((fallos++))
    fi
done

echo

if [ "$fallos" -eq 0 ]; then
    echo "VEREDICTO: OK - Todas las tareas terminaron correctamente."
    exit 0
else
    echo "VEREDICTO: FALLA - $fallos tarea(s) terminaron con error."
    exit 1
fi

