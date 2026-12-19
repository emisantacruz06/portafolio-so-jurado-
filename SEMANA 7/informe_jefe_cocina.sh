#!/usr/bin/env bash
# Informe de planificacion de CPU (El jefe de cocina) - Semana 7
# Autores: Dilan Agila y Emily Jurado
# Fecha: 2026-12-18
# Uso de IA: Asistencia para estructurar funciones y reglas del Deber 7.

UMBRAL="${1:-2.0}"
ALERTA=0

seccion_cores_smt() {
    echo "=== 1. CORES Y SMT ==="
    LOGICOS=$(nproc)
    lscpu | grep -E '^CPU\(s\)|per core|per socket'
    echo "CPU logicas (nproc): $LOGICOS"
    echo ""
}

seccion_carga() {
    echo "=== 2. CARGA (LOAD AVERAGE 1 MIN) ==="
    CARGA_1M=$(awk '{print $1}' /proc/loadavg)
    echo "Carga 1 min: $CARGA_1M (CPU logicas: $LOGICOS | Umbral: $UMBRAL)"
    EXCEDE=$(awk -v c="$CARGA_1M" -v l="$LOGICOS" -v u="$UMBRAL" 'BEGIN { print (c > l * u) ? 1 : 0 }')
    if [ "$EXCEDE" -eq 1 ]; then
        echo "Estado: [ALERTA] La carga supera CPU * umbral."
        ALERTA=1
    else
        echo "Estado: [OK] Carga dentro del limite."
    fi
    echo ""
}

seccion_top_hilos() {
    echo "=== 3. TOP 5 PROCESOS CON MAS HILOS (NLWP) ==="
    ps -eo pid,nlwp,comm --sort=-nlwp | head -n 6
    echo ""
}

seccion_cambios_involuntarios() {
    echo "=== 4. TOP 5 PROCESOS CON MAS CAMBIOS INVOLUNTARIOS ==="
    for f in /proc/[0-9]*/status; do
        [ -r "$f" ] || continue
        pid=$(basename "$(dirname "$f")")
        name=$(awk '/^Name:/{print $2}' "$f")
        nonvol=$(awk '/^nonvoluntary_ctxt_switches:/{print $2}' "$f")
        [ -n "$nonvol" ] && echo "$nonvol PID=$pid ($name)"
    done | sort -rn | head -n 5
    echo ""
}

seccion_prioridades() {
    echo "=== 5. PRIORIDADES (nice != 0 o tiempo real) ==="
    ps -eo pid,cls,ni,pri,comm | awk 'NR==1 || $3 != 0 || ($2 == "FF" || $2 == "RR")' | head -n 11
    echo ""
}

seccion_veredicto() {
    echo "=== 6. VEREDICTO FINAL ==="
    if [ "$ALERTA" -eq 1 ]; then
        echo "RESULTADO: ALERTA (codigo de salida 1)"
        exit 1
    else
        echo "RESULTADO: OK (codigo de salida 0)"
        exit 0
    fi
}

seccion_cores_smt
seccion_carga
seccion_top_hilos
seccion_cambios_involuntarios
seccion_prioridades
seccion_veredicto