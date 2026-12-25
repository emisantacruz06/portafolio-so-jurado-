<#
.SYNOPSIS
    Informe de planificacion de CPU (El jefe de cocina) - Semana 7
.DESCRIPCION
    Revisa cores/SMT, cola de listos, procesos con mas hilos, cambios de contexto y prioridades.
    Autores: Emily Jurado y Dilan Agila
    Fecha: 2026-12-18
    Uso de IA: Asistencia para estructurar funciones y formato de salida.
#>
param(
    [double]$Umbral = 2.0
)

$ErrorActionPreference = 'SilentlyContinue'
$script:HayAlerta = $false

function Seccion-CoresYSMT {
    Write-Host "=== 1. CORES Y SMT ===" -ForegroundColor Cyan
    $cpu = Get-CimInstance Win32_Processor | Select-Object -First 1
    $cores = $cpu.NumberOfCores
    $logicos = $cpu.NumberOfLogicalProcessors
    $smt = if ($logicos -gt $cores) { "SI (Hyper-Threading / SMT activo)" } else { "NO" }
    Write-Host "Cores fisicos       : $cores"
    Write-Host "Procesadores logicos: $logicos"
    Write-Host "SMT detectado       : $smt"
    Write-Host ""
    return $logicos
}

function Seccion-Carga ($logicos) {
    Write-Host "=== 2. CARGA (COLA DE LISTOS) ===" -ForegroundColor Cyan
    $sys = Get-CimInstance Win32_PerfFormattedData_PerfOS_System
    $cola = $sys.ProcessorQueueLength
    $limite = $logicos * $Umbral
    Write-Host "Cola de listos actual: $cola (Limite: $limite = $logicos CPU * $Umbral)"
    if ($cola -gt $limite) {
        Write-Host "Estado: [ALERTA] Cola de listos supera el umbral." -ForegroundColor Red
        $script:HayAlerta = $true
    } else {
        Write-Host "Estado: [OK] Cola de listos normal." -ForegroundColor Green
    }
    Write-Host ""
}

function Seccion-TopHilos {
    Write-Host "=== 3. TOP 5 PROCESOS CON MAS HILOS ===" -ForegroundColor Cyan
    Get-Process | Sort-Object { $_.Threads.Count } -Descending | Select-Object -First 5 `
        @{Name='PID';Expression={$_.Id}},
        @{Name='Proceso';Expression={$_.ProcessName}},
        @{Name='Hilos';Expression={$_.Threads.Count}} | Format-Table -AutoSize
}

function Seccion-CambiosContexto {
    Write-Host "=== 4. CAMBIOS DE CONTEXTO POR SEGUNDO ===" -ForegroundColor Cyan
    $sys = Get-CimInstance Win32_PerfFormattedData_PerfOS_System
    Write-Host "Cambios de contexto/seg (sistema): $($sys.ContextSwitchesPersec)"
    Write-Host "Total de hilos en el equipo      : $($sys.Threads)"
    Write-Host ""
}

function Seccion-Prioridades {
    Write-Host "=== 5. PRIORIDADES DISTINTAS DE NORMAL (BasePriority != 8) ===" -ForegroundColor Cyan
    Get-Process | Where-Object { $_.BasePriority -ne 8 -and $_.Id -ne 0 } |
        Select-Object -First 10 Id, ProcessName, BasePriority, PriorityClass | Format-Table -AutoSize
}

function Seccion-Veredicto {
    Write-Host "=== 6. VEREDICTO FINAL ===" -ForegroundColor Cyan
    if ($script:HayAlerta) {
        Write-Host "RESULTADO: ALERTA (codigo de salida 1)" -ForegroundColor Red
        exit 1
    } else {
        Write-Host "RESULTADO: OK (codigo de salida 0)" -ForegroundColor Green
        exit 0
    }
}

$numLogicos = Seccion-CoresYSMT
Seccion-Carga -logicos $numLogicos
Seccion-TopHilos
Seccion-CambiosContexto
Seccion-Prioridades
Seccion-Veredicto
