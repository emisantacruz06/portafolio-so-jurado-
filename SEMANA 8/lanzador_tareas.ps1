
# =============================================================================
#  lanzador_tareas.ps1 · Deber 8 · Sistemas Operativos · EPN
# -----------------------------------------------------------------------------
#  Lanza cada orden de una lista como un proceso hijo (powershell.exe -Command),
#  las deja correr a la vez, espera a cada una, anota su código de salida y su
#  duración, e imprime un veredicto.
#  Código de salida: 0 si todas terminaron con 0; 1 si alguna falló;
#  2 si hay un error de uso.
#  Uso: powershell.exe -File .\lanzador_tareas.ps1 .\tareas_windows.txt
#  Integrantes: Dilan Agila · Emily Jurado
# =============================================================================
param([string]$Archivo)

# ---------------------------------------------------------------- 1 · leer la lista
Write-Output "== 1 · Lista de tareas =="
if (-not $Archivo -or -not (Test-Path -LiteralPath $Archivo)) {
    Write-Error "Uso: powershell.exe -File lanzador_tareas.ps1 <archivo de tareas>"
    exit 2
}
$tareas = @(Get-Content -LiteralPath $Archivo | Where-Object {
    $_.Trim() -ne '' -and -not $_.Trim().StartsWith('#')
})

Write-Output "Tareas leídas: $($tareas.Count)"
if ($tareas.Count -eq 0) { Write-Output "La lista está vacía."; exit 2 }

# --------------------------------- 2 · lanzar cada tarea (CreateProcess: crear y cargar a la vez)
Write-Output ""
Write-Output "== 2 · Lanzamiento (Start-Process llama a CreateProcess por cada una) =="
$pwshExe = (Get-Process -Id $PID).Path
$procesos = @()


for ($i = 0; $i -lt $tareas.Count; $i++) {
    $inicio = Get-Date

    $scriptHijo = '$ErrorActionPreference = "Stop"; try { ' +
        $tareas[$i] +
        '; if ($?) { exit 0 } else { exit 1 } } catch { exit 1 }'

    $codificado = [Convert]::ToBase64String(
        [Text.Encoding]::Unicode.GetBytes($scriptHijo)
    )

    $argumentos = "-NoProfile -EncodedCommand $codificado"

    $p = Start-Process -FilePath $pwshExe -ArgumentList $argumentos `
        -NoNewWindow -PassThru

    $null = $p.Handle

    $procesos += [PSCustomObject]@{
        N         = $i + 1
        Proceso   = $p
        PID       = $p.Id
        Inicio    = $inicio
        Tarea     = $tareas[$i]
        Codigo    = $null
        Duracion  = $null
    }

    Write-Output "[$($i+1)] PID $($p.Id) PPID $PID $($tareas[$i])"
}

# ------------------------------------------- 3 · esperar a cada una (wait = retirar la ficha)
Write-Output ""
Write-Output "== 3 · Espera y códigos de salida =="

$pendientes = @($procesos)

while ($pendientes.Count -gt 0) {
    $terminado = $pendientes | Where-Object { $_.Proceso.HasExited } |
        Select-Object -First 1

    if ($null -eq $terminado) {
        Start-Sleep -Milliseconds 50
        continue
    }

    $terminado.Proceso.WaitForExit()
    $terminado.Codigo = $terminado.Proceso.ExitCode
    $terminado.Duracion = [math]::Round(
        ($terminado.Proceso.ExitTime - $terminado.Inicio).TotalSeconds, 1
    )

    Write-Output "[$($terminado.N)] PID $($terminado.PID) terminó con código $($terminado.Codigo)"

    $pendientes = @($pendientes | Where-Object { $_.PID -ne $terminado.PID })
}

# ------------------------------------------------------------- 4 · tabla y veredicto
Write-Output ""
Write-Output "== 4 · Resumen =="

$procesos | Format-Table N, PID, Codigo, Duracion, Tarea -AutoSize

$fallos = @($procesos | Where-Object { $_.Codigo -ne 0 }).Count

if ($fallos -eq 0) {
    Write-Output "VEREDICTO: OK - Todas las tareas terminaron correctamente."
    exit 0
}
else {
    Write-Output "VEREDICTO: FALLA - $fallos tarea(s) terminaron con error."
    exit 1
}


