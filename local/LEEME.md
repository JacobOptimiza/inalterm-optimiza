# inalterm compacto para RustyFiles

Base oficial [gelenmedya/inalterm v0.1.7](https://github.com/gelenmedya/inalterm/releases/tag/v0.1.7). La rama local/compact conserva el historial oficial. La copia de trabajo está en %USERPROFILE%\programacion\inalterm. Los cambios se mantienen en Git y no se publican.

## Uso

La flecha junto a + abre los perfiles, las divisiones, el árbol, la paleta y los ajustes. En el menú, pulsa la carpeta para elegir un directorio superior como raíz del árbol. Al pie se muestran el perfil, las dimensiones, el tema, el material, la versión y el aviso informativo si hay una actualización oficial pendiente, sin acción de salto a ella. Los indicadores y avisos permanecen en las pestañas. El espacio libre junto a los botones de ventana sirve para arrastrar la ventana. En una división superior derecha de menos de 280 píxeles lógicos los controles de ventana se colocan encima de esa fila para no tapar pestañas o botones.

## Actualización

1. Guarda el trabajo. Puedes actualizar desde el propio inalterm con `inalterm update` en nushell; si el exe está en uso se aparta como inalterm.prev.exe y hay que reiniciar inalterm para usar la nueva versión. Mantén instalado Rust estable para Windows MSVC y las herramientas de compilación de Visual Studio.
2. En los complementos de RustyFiles, instala manualmente la versión oficial que indica el aviso. Deja terminar la actualización para que incluya el motor de consola y las bibliotecas correspondientes. Hasta recompilar verás la interfaz oficial. El interruptor de instalación automática está desactivado para todos los complementos.
3. Ejecuta el siguiente comando. Si ya tienes la versión deseada, puedes saltar el paso anterior.

~~~powershell
pwsh.exe -NoProfile -File "$HOME\programacion\inalterm\local\Actualizar.ps1" -Equilibrado
~~~

El parámetro opcional -Equilibrado selecciona ese plan durante la compilación y las pruebas de Rust y recupera el plan anterior en finally. Sin él se conserva el plan activo. Con -SoloPrueba se incorpora el código oficial y se comprueba la compilación sin instalar el ejecutable.

El script lee installed.json, busca la etiqueta oficial coincidente y conserva una única rama de respaldo antes del merge, respaldo/ultimo, borrando cualquier rama respaldo/* anterior. Una colisión cancela el merge. Resuelve la actualización en una rama de prueba y revisa los cambios de upstream antes de integrarlos en local/compact. No fuerces el reemplazo de los archivos completos. Si ya se integró la versión y falla la compilación, el código queda disponible para corregirlo y la instalación se conserva.

La compilación usa cargo build --locked --release con el perfil release oficial (optimización 3, LTO thin, 4 unidades de generación, strip). Después ejecuta las pruebas del workspace y un arranque en un perfil temporal. El instalador solo sustituye inalterm.exe de la versión registrada; si está en uso y el reemplazo directo falla, lo renombra a inalterm.prev.exe, coloca el nuevo y avisa de reiniciar, sin cerrar el proceso y restaurando el nombre si algo falla. El .prev se limpia al empezar la próxima instalación si ya no está en uso; si sigue en uso, la instalación aborta sin tocar nada. Conserva el original por SHA-256 en Tools\Inalterm\Respaldo bajo su versión. No cambia installed.json, los temas, las sesiones, los accesos ni el ejecutable de RustyFiles.

## Máximo de versiones

Sin plaga de copias: en todo el flujo rigen estos máximos y la limpieza es automática.

- **Un solo inalterm.prev.exe** junto al instalado, sin variantes .prev.1 ni similares. Al empezar cada instalación se eliminan el .prev y los temporales huérfanos si están libres; si el .prev sigue en uso, se aborta sin tocar instalación ni respaldo y hay que reiniciar inalterm.
- **Un solo respaldo recuperable** por versión registrada: el ejecutable que marca anterior.txt en Tools\Inalterm\Respaldo\<versión>. Tras verificar una instalación se eliminan los respaldos huérfanos de esa versión y las carpetas de respaldo de versiones ya no registradas. Los ajustes guardados en Tools\Inalterm\Respaldo no se tocan. Durante la operación puede coexistir el respaldo nuevo hasta verificarlo; al terminar queda uno.
- **Una sola rama de respaldo** en Git: respaldo/ultimo. Antes de crearla para un merge se borra cualquier rama respaldo/* anterior; no se acumulan ramas por versión ni por fecha.

## Volver al ejecutable anterior de la misma versión

~~~powershell
pwsh.exe -NoProfile -File "$HOME\programacion\inalterm\local\Actualizar.ps1" -Restaurar
~~~

Esta operación intercambia la compilación activa con la anterior de esa misma versión, así que sigue habiendo un solo respaldo y volver a ejecutarla deshace el intercambio. El script de restauración no cambia las preferencias.

## Verificación manual después de actualizar

- Abre desde RustyFiles una ruta con espacios y comprueba el directorio, el tema y PowerShell.
- Añade una pestaña, arrástrala, crea divisiones a la derecha y debajo, amplía y restaura un panel.
- Comprueba los controles de ventana y el menú, incluidas las opciones con la ventana estrecha.
- Para ensayar el protocolo de estado, ejecuta en una pestaña de prueba de PowerShell y comprueba el progreso, la espera y la limpieza del indicador.

~~~powershell
[Console]::Write("`e]7501;state=working:progress=42:app=codex`a")
[Console]::Write("`e]7501;state=blocked:app=codex`a")
[Console]::Write("`e]7501;state=clear`a")
~~~

El diseño compacto está aislado en crates/inal-panes/src/compact.rs y crates/inalterm/src/app/compact.rs. Los puntos de conexión están en lib.rs del grupo de paneles y app.rs de la ventana. No se altera el motor de terminal, el transporte de procesos ni el protocolo de agentes.
