# =============================================================================
#  Deber 6 · Radiografía de procesos (Windows)
#  Sistemas Operativos · EPN · Semana 6
# -----------------------------------------------------------------------------
#  Autores:   Dilan Agila, Emily Jurado
#  Fecha:     2026-12-11
#  Uso de IA: Se utilizó IA para comprender el funcionamiento del script y
#             revisar la función de sus secciones y comandos.
# -----------------------------------------------------------------------------
#  Qué hace: revisa el tablero de procesos del equipo y da un veredicto.
#    1 · Tablero              procesos, hilos y procesos que no responden
#    2 · Procesos por dueño   cuántos procesos tiene cada usuario
#    3 · Los que más consumen los 5 con más CPU (s) y los 5 con más memoria (MB)
#    4 · Zombis y huérfanos   Windows no tiene zombis: se listan los huérfanos
#                             (su padre ya no existe) y los que no responden
#    5 · Servicios            en marcha y fallidos
#    6 · Agenda               tareas programadas y su próxima ejecución
#    7 · Veredicto            ALERTA/OK por sección; código 0 (todo OK) o 1
#
#  Uso:
#    .\radiografia_procesos.ps1
#    .\radiografia_procesos.ps1 -Muestra .\muestras_procesos_windows.csv
#
#  Sin administrador no se ve el dueño de los procesos de otros usuarios:
#  aparecen como «(sin permiso)». Con -Muestra se usan datos de un CSV.
# =============================================================================

param(
    [int]$Umbral = 1,
    [string]$Muestra = ""
)

$estado = [ordered]@{}
$equipo = $env:COMPUTERNAME
$salida = "radiografia_{0}_{1}.txt" -f $equipo, (Get-Date -Format "yyyyMMdd_HHmm")

function Titulo([string]$t) {
    ""
    "=== $t ==="
}

function Marca([int]$n, [string]$v) {
    $script:estado["$n"] = $v
    "→ Sección ${n}: $v"
}

# Obtiene una sola foto del tablero, con las mismas columnas venga de donde venga.
function Foto {
    if ($Muestra) {
        Import-Csv $Muestra | ForEach-Object {
            [pscustomobject]@{
                Id        = [int]$_.Id
                ParentId  = [int]$_.ParentId
                Name      = $_.Name
                Owner     = $_.Owner
                CPU       = [double]$_.CPU
                MemMB     = [double]$_.MemMB
                Threads   = [int]$_.Threads
                Responding = ($_.Responding -eq 'True')
            }
        }
        return
    }

    $cim = @{}
    Get-CimInstance Win32_Process | ForEach-Object {
        $cim[[int]$_.ProcessId] = $_
    }

    foreach ($p in Get-Process) {
        $c = $cim[$p.Id]
        $dueno = "(sin permiso)"

        if ($c) {
            $o = Invoke-CimMethod -InputObject $c -MethodName GetOwner -ErrorAction SilentlyContinue
            if ($o -and $o.ReturnValue -eq 0) {
                $dueno = $o.User
            }
        }

        $cpu = 0
        if ($null -ne $p.CPU) {
            $cpu = [math]::Round([double]$p.CPU, 1)
        }

        $memoria = [math]::Round($p.WorkingSet64 / 1MB, 1)
        $hilos = 0
        try {
            $hilos = $p.Threads.Count
        } catch {
            $hilos = 0
        }

        $responde = $true
        try {
            $responde = [bool]$p.Responding
        } catch {
            $responde = $true
        }

        [pscustomobject]@{
            Id         = $p.Id
            ParentId   = $(if ($c) { [int]$c.ParentProcessId } else { 0 })
            Name       = $p.ProcessName
            Owner      = $dueno
            CPU        = $cpu
            MemMB      = $memoria
            Threads    = $hilos
            Responding = $responde
        }
    }
}

$tablero = @(Foto)

# --- 1 · Tablero ---------------------------------------- (Taller 2) --------
function Seccion1 {
    Titulo "1 · Tablero"

    $procesos = $tablero.Count
    $hilos = ($tablero | Measure-Object -Property Threads -Sum).Sum
    if ($null -eq $hilos) { $hilos = 0 }
    $noResponden = @($tablero | Where-Object { -not $_.Responding }).Count

    "Procesos encontrados: $procesos"
    "Hilos encontrados: $hilos"
    "Procesos que no responden: $noResponden"

    Marca 1 "OK"
}

# --- 2 · Procesos por dueño ----------------------------- (en casa) ---------
function Seccion2 {
    Titulo "2 · Procesos por dueño"

    $tablero |
        Group-Object -Property Owner |
        Sort-Object -Property Count -Descending |
        Select-Object -First 10 |
        ForEach-Object {
            "{0,-25} {1,5} proceso(s)" -f $_.Name, $_.Count
        }

    Marca 2 "OK"
}

# --- 3 · Los que más consumen --------------------------- (en casa) ---------
function Seccion3 {
    Titulo "3 · Los que más consumen"

    "Cinco procesos con mayor uso acumulado de CPU (segundos):"
    $tablero |
        Sort-Object -Property CPU -Descending |
        Select-Object -First 5 |
        ForEach-Object {
            "{0,6}  {1,-22} CPU: {2,8} s  Dueño: {3}" -f $_.Id, $_.Name, $_.CPU, $_.Owner
        }

    ""
    "Cinco procesos con mayor uso de memoria (MB):"
    $tablero |
        Sort-Object -Property MemMB -Descending |
        Select-Object -First 5 |
        ForEach-Object {
            "{0,6}  {1,-22} Memoria: {2,8} MB  Dueño: {3}" -f $_.Id, $_.Name, $_.MemMB, $_.Owner
        }

    Marca 3 "OK"
}

# --- 4 · Zombis y huérfanos ----------------------------- (en casa) ---------
function Seccion4 {
    Titulo "4 · Zombis y huérfanos (umbral de «no responde»: $Umbral)"

    "Windows no maneja los procesos con estado zombi como Linux."
    $ids = @{}
    $tablero | ForEach-Object {
        $ids[[int]$_.Id] = $true
    }

    $huerfanos = @(
        $tablero | Where-Object {
            $_.ParentId -gt 4 -and -not $ids.ContainsKey([int]$_.ParentId)
        }
    )
    $noResponden = @(
        $tablero | Where-Object { -not $_.Responding }
    )

    "Procesos huérfanos encontrados: $($huerfanos.Count)"
    if ($huerfanos.Count -gt 0) {
        $huerfanos |
            Select-Object Id, ParentId, Name |
            Format-Table -AutoSize
    }

    "Procesos que no responden: $($noResponden.Count)"
    if ($noResponden.Count -gt 0) {
        $noResponden |
            Select-Object Id, Name |
            Format-Table -AutoSize
    }

    if ($noResponden.Count -ge $Umbral) {
        Marca 4 "ALERTA"
    } else {
        Marca 4 "OK"
    }
}

# --- 5 · Servicios -------------------------------------- (Taller 2) --------
function Seccion5 {
    Titulo "5 · Servicios"

    $serv = @(Get-CimInstance Win32_Service)

    $enMarcha = @($serv | Where-Object { $_.State -eq 'Running' })
    "Servicios en marcha: $($enMarcha.Count)"
    $enMarcha |
        Select-Object -First 10 Name, DisplayName, State |
        Format-Table -AutoSize

    $fallidos = @(
        $serv | Where-Object {
            $_.StartMode -eq 'Auto' -and
            $_.State -eq 'Stopped' -and
            $_.ExitCode -ne 0
        }
    )

    "Servicios automáticos detenidos con código de salida distinto de 0: $($fallidos.Count)"
    if ($fallidos.Count -gt 0) {
        $fallidos |
            Select-Object Name, State, StartMode, ExitCode |
            Format-Table -AutoSize
        Marca 5 "ALERTA"
    } else {
        "No se encontraron servicios que cumplan la condición de fallo."
        Marca 5 "OK"
    }
}

# --- 6 · Agenda ----------------------------------------- (en casa) ---------
function Seccion6 {
    Titulo "6 · Agenda del gerente (tareas programadas)"

    $tareas = @(
        Get-ScheduledTask -ErrorAction SilentlyContinue |
            Where-Object { $_.State -ne 'Disabled' }
    )

    $proximas = foreach ($tarea in $tareas) {
        $info = Get-ScheduledTaskInfo -InputObject $tarea -ErrorAction SilentlyContinue
        if ($info -and $info.NextRunTime) {
            [pscustomobject]@{
                ProximaEjecucion = $info.NextRunTime
                Tarea = $tarea.TaskName
                Ruta = $tarea.TaskPath
            }
        }
    }

    if ($proximas) {
        $proximas |
            Sort-Object -Property ProximaEjecucion |
            Select-Object -First 10 |
            Format-Table ProximaEjecucion, Tarea, Ruta -AutoSize
    } else {
        "No se encontraron tareas con próxima ejecución registrada."
    }

    Marca 6 "OK"
}

# --- 7 · Veredicto -------------------------------------- (en casa) ---------
function Seccion7 {
    Titulo "7 · Veredicto"

    $alertas = 0
    foreach ($n in 1..6) {
        $valor = $script:estado["$n"]
        "Sección ${n}: $valor"
        if ($valor -eq "ALERTA") {
            $alertas++
        }
    }

    if ($alertas -gt 0) {
        "Veredicto general: ALERTA ($alertas sección(es) con alerta)."
        $script:codigo = 1
    } else {
        "Veredicto general: OK (no se encontraron alertas)."
        $script:codigo = 0
    }
}

$script:codigo = 0

& {
    $m = if ($Muestra) { " · muestra: $Muestra" } else { "" }
    "Radiografía de procesos · $equipo · $(Get-Date -Format 'yyyy-MM-dd HH:mm')$m"
    Seccion1
    Seccion2
    Seccion3
    Seccion4
    Seccion5
    Seccion6
    Seccion7
} | Tee-Object -FilePath $salida

""
"Informe guardado en: $salida"
exit $script:codigo
