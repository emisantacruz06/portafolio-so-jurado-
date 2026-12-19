# Ayuda Memoria · Semana 7: Planificación de CPU, Hilos y Multinúcleo

## Conceptos clave
* **Apropiación (Preemption):** El kernel recupera la CPU gracias a la interrupción del temporizador cuando un proceso agota su quantum ($q$).
* **Cambio de contexto:** Guardar los registros y el PC del proceso/hilo saliente en su PCB/TCB y cargar los del entrante. Tiene un costo $s$.
* **Eficiencia del turno (Round Robin):** $\eta = \frac{q}{q + s}$. Si $q$ es muy pequeño se pierde tiempo cambiando; si es muy grande, RR se comporta como FCFS.
* **SMT (Simultaneous Multithreading / Hyper-Threading):** Un core físico expone dos CPU lógicas (ganancia típica del 15–30 %, no del doble).
* **Ley de Amdahl:** $S(P) = \frac{1}{f + (1 - f)/P}$, donde $f$ es la fracción serial y $P = \min(\text{hilos}, \text{cores})$. El techo máximo con infinitos cores es $1/f$.

## Comandos equivalentes (Linux vs. Windows)

| Qué queremos hacer | Linux (AlmaLinux 10) | Windows (PowerShell) |
| :--- | :--- | :--- |
| **Contar CPU lógicas y cores (SMT)** | `nproc` / `lscpu \| grep -E '^CPU\(s\)\|per core\|per socket'` | `Get-CimInstance Win32_Processor \| Select NumberOfCores, NumberOfLogicalProcessors` |
| **Ver carga / cola de listos** | `cat /proc/loadavg` | `Get-CimInstance Win32_PerfFormattedData_PerfOS_System \| Select ProcessorQueueLength` |
| **Cambios de contexto por segundo** | `vmstat 1 5` (columna `cs`) | `Get-CimInstance Win32_PerfFormattedData_PerfOS_System \| Select ContextSwitchesPersec` |
| **Cambios voluntarios / involuntarios** | `grep ctxt /proc/<PID>/status` | `Get-CimInstance Win32_PerfFormattedData_PerfProc_Thread -Filter "IDProcess=<PID>"` |
| **Ver hilos de un proceso** | `ps -L -o pid,tid,psr,stat,pcpu,comm -p <PID>` / `ls /proc/<PID>/task` | `(Get-Process -Id <PID>).Threads \| Select Id, ThreadState` |
| **Fijar afinidad de CPU** | `taskset -c 0 <comando>` / `taskset -cp <PID>` | `$p.ProcessorAffinity = 1` (máscara de bits: 1=core 0, 3=cores 0 y 1) |
| **Ver y cambiar prioridad** | `ps -o pid,cls,ni,pri,comm` / `renice 10 -p <PID>` | `(Get-Process -Id $PID).PriorityClass` / `$p.PriorityClass = 'BelowNormal'` |
```[cite: 8, 9, 10, 12, 34, 39, 40, 67, 77]
