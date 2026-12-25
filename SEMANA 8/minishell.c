/* minishell.c · Sistemas Operativos · EPN · Semana 8 · Taller 1, reto (paso 5 del lanzador)
 * Paso 5 del lanzador: en lugar de leer las órdenes de un archivo (paso 4),
 * las lee del teclado, una por una. Un shell mínimo: lee una orden,
 * crea un hijo con fork(), el hijo cambia
 * de programa con execvp() y ... el padre NO espera. Ese es el reto.
 * Compilar:  gcc -Wall -o minishell minishell.c
 * Ejecutar:  ./minishell        (escriban «salir» para terminar)
 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <sys/wait.h>

#define MAX_ARGS 32

int main(void)
{
    char linea[512];
    char *args[MAX_ARGS];

    for (;;) {
        printf("minishell$ ");
        fflush(stdout);
        if (fgets(linea, sizeof linea, stdin) == NULL)      /* Ctrl+D */
            break;

        int n = 0;                                           /* separar la línea en palabras */
        for (char *p = strtok(linea, " \t\n"); p && n < MAX_ARGS - 1; p = strtok(NULL, " \t\n"))
            args[n++] = p;
        args[n] = NULL;
        if (n == 0) continue;
        if (strcmp(args[0], "salir") == 0) break;

        pid_t pid = fork();                                  /* 1 · fork */
        if (pid < 0) { perror("fork"); continue; }

        if (pid == 0) {                                      /* hijo */
            execvp(args[0], args);                           /* 2 · exec */
            perror(args[0]);                                 /* solo llega aquí si exec falló */
            exit(127);
        }
        /* padre: esperar al hijo y recoger su código de salida */
        int estado;
        pid_t resultado = waitpid(pid, &estado, 0);

        if (resultado < 0) {
            perror("waitpid");
            continue;
        }

        if (WIFEXITED(estado)) {
            printf("[código %d]\n", WEXITSTATUS(estado));
        } else {
            printf("[proceso terminado de forma anormal]\n");
        }
    }
    return 0;
}
