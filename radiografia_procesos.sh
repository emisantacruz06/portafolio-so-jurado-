#!/usr/bin/env bash
# =============================================================================
#  Deber 6 · Radiografía de procesos (Linux)
#  Sistemas Operativos · EPN · Semana 6
# -----------------------------------------------------------------------------
#  Autores:   Dilan Agila, Emily Jurado
#  Fecha:     2026-12-10
#  Uso de IA: Se utilizó IA para la revisión y el entendimiento del script.
# -----------------------------------------------------------------------------
#  Qué hace: revisa procesos, consumo de recursos, zombis, servicios y agenda.
#    1 · Tablero por estado
#    2 · Procesos por dueño
#    3 · Los que más consumen CPU y memoria
#    4 · Zombis y su padre
#    5 · Servicios en marcha y fallidos
#    6 · Temporizadores de systemd y crontab del usuario
#    7 · Veredicto general
#
#  Uso:
#    chmod +x radiografia_procesos.sh
#    ./radiografia_procesos.sh
#    ./radiografia_procesos.sh -m muestras_ps_linux.txt -u 1
#    ./radiografia_procesos.sh -m muestras_ps_linux.txt -u 1; echo $?
#
#  No necesita sudo. Con -m, las secciones 1–4 usan el archivo de muestra.
#  ALERTA en sección 4 si hay UMBRAL zombis o más; en sección 5 si hay
#  algún servicio fallido. Las demás secciones son informativas.
# =============================================================================

set -u
export LC_ALL=C

UMBRAL=1
MUESTRA=""
declare -A ESTADO

while getopts "u:m:h" op; do
    case "$op" in
        u) UMBRAL="$OPTARG" ;;
        m) MUESTRA="$OPTARG" ;;
        h)
            echo "Uso: $0 [-u UMBRAL_ZOMBIS] [-m ARCHIVO_MUESTRA]"
            exit 0
            ;;
        *)
            echo "Uso: $0 [-u UMBRAL_ZOMBIS] [-m ARCHIVO_MUESTRA]"
            exit 2
            ;;
    esac
done

if ! [[ "$UMBRAL" =~ ^[1-9][0-9]*$ ]]; then
    echo "Error: el umbral debe ser un entero positivo."
    exit 2
fi

if [ -n "$MUESTRA" ] && [ ! -r "$MUESTRA" ]; then
    echo "No puedo leer la muestra: $MUESTRA"
    exit 2
fi

EQUIPO="$(hostname -s 2>/dev/null || echo equipo)"
SALIDA="radiografia_${EQUIPO}_$(date +%Y%m%d_%H%M).txt"

titulo() {
    printf '\n=== %s ===\n' "$1"
}

marca() {
    ESTADO["$1"]="$2"
    printf '→ Sección %s: %s\n' "$1" "$2"
}

# Se toma una sola fotografía para que las secciones 1–4 usen los mismos datos.
if [ -n "$MUESTRA" ]; then
    FOTO="$(grep -v -e '^ *PID' -e '^#' -e '^ *$' "$MUESTRA")"
else
    FOTO="$(ps -eo pid=,ppid=,user=,stat=,pcpu=,pmem=,comm=)"
fi

tablero() {
    printf '%s\n' "$FOTO"
}

# --- 1 · Tablero por estado --------------------------------------------------
seccion1() {
    titulo "1 · Tablero por estado"

    echo "Total de procesos: $(tablero | awk 'NF {n++} END {print n+0}')"
    echo "Cantidad de procesos por estado:"

    tablero |
        awk 'NF {print substr($4,1,1)}' |
        sort |
        uniq -c |
        sort -rn |
        while read -r n e; do
            case "$e" in
                R) descripcion="Ejecucion o listo" ;;
                S) descripcion="Dormido interrumpible" ;;
                D) descripcion="Espera no interrumpible" ;;
                T) descripcion="Detenido" ;;
                Z) descripcion="Zombi" ;;
                I) descripcion="Inactivo del nucleo" ;;
                *) descripcion="Otro estado" ;;
            esac
            printf '%-3s %-3s %s\n' "$n" "$e" "$descripcion"
        done

    marca 1 OK
}

# --- 2 · Procesos por dueño --------------------------------------------------
seccion2() {
    titulo "2 · Procesos por dueño"

    printf '%-8s %s\n' "CANTIDAD" "USUARIO"
    tablero |
        awk 'NF {print $3}' |
        sort |
        uniq -c |
        sort -rn |
        head -n 10

    marca 2 OK
}

# --- 3 · Los que más consumen ------------------------------------------------
seccion3() {
    titulo "3 · Los que más consumen"

    echo "Cinco procesos con mayor uso de CPU:"
    printf '%-8s %-16s %-8s %-8s %s\n' "PID" "USUARIO" "%CPU" "%MEM" "NOMBRE"
    tablero |
        sort -k5,5nr |
        head -n 5 |
        awk '{printf "%-8s %-16s %-8s %-8s %s\n", $1, $3, $5, $6, $7}'

    echo
    echo "Cinco procesos con mayor uso de memoria:"
    printf '%-8s %-16s %-8s %-8s %s\n' "PID" "USUARIO" "%CPU" "%MEM" "NOMBRE"
    tablero |
        sort -k6,6nr |
        head -n 5 |
        awk '{printf "%-8s %-16s %-8s %-8s %s\n", $1, $3, $5, $6, $7}'

    marca 3 OK
}

# --- 4 · Zombis y su padre ---------------------------------------------------
seccion4() {
    titulo "4 · Zombis y su padre (umbral: $UMBRAL)"

    zombis="$(tablero | awk 'NF && substr($4,1,1)=="Z" {print $1, $2, $3, $7}')"
    cantidad="$(printf '%s\n' "$zombis" | awk 'NF {n++} END {print n+0}')"

    echo "Cantidad de procesos zombi: $cantidad"

    if [ "$cantidad" -gt 0 ]; then
        printf '%-8s %-8s %-16s %-20s %s\n' "PID" "PPID" "USUARIO" "PROCESO" "PADRE"
        while read -r pid ppid usuario nombre; do
            [ -n "${pid:-}" ] || continue
            padre="$(tablero | awk -v p="$ppid" '$1==p {print $7; exit}')"
            [ -n "$padre" ] || padre="No aparece en la foto"
            printf '%-8s %-8s %-16s %-20s %s\n' \
                "$pid" "$ppid" "$usuario" "$nombre" "$padre"
        done <<< "$zombis"
        echo "Un zombi desaparece cuando su proceso padre recoge su estado con wait()."
    else
        echo "No se encontraron procesos zombi."
    fi

    if [ "$cantidad" -ge "$UMBRAL" ]; then
        marca 4 ALERTA
    else
        marca 4 OK
    fi
}

# --- 5 · Platos de la casa ---------------------------------------------------
seccion5() {
    titulo "5 · Platos de la casa (servicios)"

    en_marcha="$(systemctl list-units --type=service --state=running --no-legend --plain --no-pager 2>/dev/null | awk 'NF {n++} END {print n+0}')"
    fallidos="$(systemctl list-units --type=service --state=failed --no-legend --plain --no-pager 2>/dev/null | awk 'NF {print $1}')"
    cantidad_fallidos="$(printf '%s\n' "$fallidos" | awk 'NF {n++} END {print n+0}')"

    echo "Servicios en marcha: $en_marcha"
    echo "Servicios fallidos: $cantidad_fallidos"

    if [ "$cantidad_fallidos" -gt 0 ]; then
        echo "Unidades fallidas:"
        printf '%s\n' "$fallidos"
        marca 5 ALERTA
    else
        echo "No se encontraron servicios fallidos."
        marca 5 OK
    fi
}

# --- 6 · Agenda --------------------------------------------------------------
seccion6() {
    titulo "6 · Agenda del gerente (temporizadores)"

    echo "Temporizadores de systemd (hasta 10):"
    systemctl list-timers --no-pager --no-legend 2>/dev/null | head -n 10

    echo
    echo "Crontab del usuario:"
    if agenda="$(crontab -l 2>/dev/null)"; then
        if [ -n "$agenda" ]; then
            printf '%s\n' "$agenda"
        else
            echo "La agenda del usuario esta vacia."
        fi
    else
        echo "El usuario no tiene crontab."
    fi

    marca 6 OK
}

# --- 7 · Veredicto -----------------------------------------------------------
seccion7() {
    titulo "7 · Veredicto"

    alertas=0
    for n in 1 2 3 4 5 6; do
        estado="${ESTADO[$n]:-SIN ESTADO}"
        printf 'Sección %s: %s\n' "$n" "$estado"
        if [ "$estado" = "ALERTA" ]; then
            alertas=$((alertas + 1))
        fi
    done

    echo "Total de secciones con ALERTA: $alertas"

    if [ "$alertas" -eq 0 ]; then
        echo "VEREDICTO GENERAL: OK"
        return 0
    else
        echo "VEREDICTO GENERAL: ALERTA"
        return 1
    fi
}

principal() {
    echo "Radiografía de procesos · $EQUIPO · $(date '+%Y-%m-%d %H:%M')${MUESTRA:+ · muestra: $MUESTRA}"
    seccion1
    seccion2
    seccion3
    seccion4
    seccion5
    seccion6
    seccion7
}

# La salida se muestra en pantalla y se guarda en un informe.
# Se ejecuta principal en este mismo shell para conservar el código de retorno.
exec > >(tee "$SALIDA")
principal
codigo=$?
echo
echo "Informe guardado en: $SALIDA"
exit "$codigo"
