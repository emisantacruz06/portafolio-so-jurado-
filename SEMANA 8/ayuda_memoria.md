# Ayuda Memoria · Semana 8: API de procesos e hilos

## Linux (Bash / C)
| Acción | Comando / Llamada |
| :--- | :--- |
| Crear proceso hijo | `fork()` (devuelve `0` al hijo y el PID del hijo al padre) |
| Cambiar programa del proceso | `exec*()` (ej. `execlp`, `execvp`, `execve`) |
| Esperar al hijo y leer código | `waitpid(pid, &estado, 0)` / `WEXITSTATUS(estado)` |
| Ver árbol de procesos | `pstree -p PID` |
| Ver llamadas al sistema | `strace -f -e trace=clone,execve,wait4 ./programa` |
| Ver código de salida | `echo $?` (si murió por señal N: `128 + N`) |
| Ver hilos de un proceso | `ps -L -o pid,tid,stat,comm -p PID` |
| Crear / esperar hilo | `pthread_create()` / `pthread_join()` |
| Lanzar en segundo plano | `orden &` (el PID queda en `$!`) |
| Esperar a cualquiera que termine | `wait -n -p pid_var` |

## Windows (PowerShell)
| Acción | Comando / Llamada |
| :--- | :--- |
| Crear y cargar proceso | `CreateProcess` / `Start-Process -PassThru` |
| Ver padre (PPID) | `(Get-CimInstance Win32_Process -Filter "ProcessId=PID").ParentProcessId` |
| Terminar proceso | `Stop-Process -Id PID -Force` |
| Leer código de salida | `$p.ExitCode` o `$LASTEXITCODE` (`$?` solo da `True`/`False`) |
| Trabajo en proceso nuevo | `Start-Job { ... }` |
| Trabajo en hilo del mismo proceso | `Start-ThreadJob { ... }` |
| Ver hilos de un proceso | `(Get-Process -Id PID).Threads` |
| PID del proceso actual | `$PID` |