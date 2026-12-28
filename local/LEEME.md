# inalterm compacto para RustyFiles

Fork público [JacobOptimiza/inalterm-optimiza](https://github.com/JacobOptimiza/inalterm-optimiza), rama optimiza, sobre la base oficial [gelenmedya/inalterm v0.2.4](https://github.com/gelenmedya/inalterm/releases/tag/v0.2.4). La copia de trabajo está en %USERPROFILE%\programacion\inalterm, rama local/compact siguiendo a fork/optimiza. El repo es la fuente de verdad: lo local se actualiza desde el repo, nunca al revés.

## Uso

La flecha junto a + abre los perfiles, las divisiones, el árbol, la paleta y los ajustes. En el menú, pulsa la carpeta para elegir un directorio superior como raíz del árbol. Al pie se muestran el perfil, las dimensiones, el tema, el material, la versión y el aviso informativo si hay una actualización oficial pendiente, sin acción de salto a ella. Los indicadores y avisos permanecen en las pestañas. El espacio libre junto a los botones de ventana sirve para arrastrar la ventana. En una división superior derecha de menos de 280 píxeles lógicos los controles de ventana se colocan encima de esa fila para no tapar pestañas o botones.

## Actualización desde Nushell

Requiere Windows x64, Nushell 0.118, Git, GitHub CLI y el complemento Inalterm instalado en RustyFiles. Usa una copia limpia de la rama optimiza con origin por HTTPS o local/compact con fork por HTTPS. Configura gh auth login. Si faltan la sesión de gh y sus variables, el actualizador consulta la credencial de Git para github.com sin interacción y la limita al proceso gh.

Agrega a config.nu la línea `use "C:/ruta/inalterm/local/nushell.nu" *` con tu ruta. Solo se carga la definición del comando al iniciar la terminal. También puedes ejecutar `nu -n local/Actualizar.nu` con las mismas opciones.

| Comando | Operación |
| --- | --- |
| `inalterm update` | Consulta Git y las releases en paralelo, sincroniza por avance rápido y omite la descarga si coinciden la marca y el SHA-256 instalado. |
| `inalterm update --test` | Descarga y verifica la publicación compatible. Prueba su ventana con las DLL registradas y un perfil aislado. No instala ni sincroniza Git. |
| `inalterm update --restore` | Restaura la copia verificada de anterior.txt sin conexión. |
| `inalterm update --build` | Compila localmente y ejecuta las pruebas de Rust. Es la única opción que requiere Cargo. |

Las descargas se comprueban con SHA-256 y acreditación de GitHub para la etiqueta y el flujo exactos. El auxiliar Rust de local/bridge comprueba la ventana y corrige el destino del acceso directo si existe. Se descarga una vez en %LOCALAPPDATA%/inalterm-optimiza y se valida su huella antes de cada uso. Las sesiones abiertas continúan con su ejecutable. El respaldo de la versión se comparte con PowerShell. Nushell conserva los respaldos de versiones anteriores del complemento. No hay procesos residentes.

Hay dos fases y no se mezclan: el repo integra y publica; el actualizador local sincroniza, valida e instala.

### Fase repo: integrar una versión oficial nueva

1. Crea una rama temporal desde optimiza al día, por ejemplo actualizar/X.Y.Z, en el mismo checkout.
2. Trae la etiqueta oficial con git fetch origin tag vX.Y.Z y fusiónala con git merge --no-ff vX.Y.Z. Resuelve los conflictos a mano preservando la esencia compacta: minimalismo, espacio ganado y velocidad máxima. Revisa el diff de upstream en app.rs y los paneles, y porta a compact.rs lo que afecte a lo movido. Nunca fuerces el reemplazo de archivos completos.
3. Valida la rama temporal con inalterm update --test, Clippy una vez y revisión visual de lo afectado.
4. Actualiza versión y enlaces en README y en este LEEME, confirma y publica con git push fork actualizar/X.Y.Z:optimiza, sin force-push. Borra la rama temporal.

### Fase local: inalterm update

1. En los complementos de RustyFiles, instala manualmente la versión oficial que coincida con la del repo. Deja terminar la actualización para que incluya el motor de consola y las bibliotecas correspondientes. Hasta recompilar verás la interfaz oficial. El interruptor de instalación automática está desactivado para todos los complementos.
2. Ejecuta inalterm update en nushell, también desde el propio inalterm: si el exe está en uso se aparta como inalterm.prev.exe y hay que reiniciar inalterm para usar la nueva versión. Mantén instalado Rust estable para Windows MSVC y las herramientas de compilación de Visual Studio.

El update exige local/compact limpio, consulta fork/optimiza y solo avanza por fast-forward estricto: si hay commits locales que no están en el repo, divergencia o historial reescrito, aborta sin tocar nada y se revisa a mano. Tampoco instala si la versión del repo y la del complemento difieren: actualiza el que vaya atrás, el complemento en RustyFiles o el repo con la fase anterior. Si la sincronización cambia los scripts de local/, el actualizador se relanza una vez con la lógica nueva. Si ese commit ya está instalado y el hash coincide, sale en segundos con Ya al día.

La compilación usa cargo build --locked --release con el perfil release oficial (optimización 3, LTO thin, 4 unidades de generación, strip). Después ejecuta las pruebas del workspace y un arranque en un perfil temporal. Antes de instalar comprueba que HEAD, el árbol y el complemento registrado no cambiaron durante la prueba. El instalador solo sustituye inalterm.exe de la versión registrada; si está en uso y el reemplazo directo falla, lo renombra a inalterm.prev.exe, coloca el nuevo y avisa de reiniciar, sin cerrar el proceso y restaurando el nombre si algo falla. El .prev se limpia al empezar la próxima instalación si ya no está en uso; si sigue en uso, la instalación aborta sin tocar nada. Conserva el original por SHA-256 en Tools\Inalterm\Respaldo bajo su versión. No cambia installed.json, los temas, las sesiones, los accesos ni el ejecutable de RustyFiles. Si la compilación o la validación fallan tras sincronizar, el código local sigue reflejando el repo y el binario instalado queda intacto: no hay rollback automático de HEAD.

Modos: inalterm update --test valida la rama limpia actual sin sincronizar ni instalar, también la rama temporal de la fase repo y commits aún sin publicar; si la versión difiere del complemento, avisa sin abortar. inalterm update --restore intercambia con el respaldo sin tocar Git. El parámetro opcional -Equilibrado de Actualizar.ps1 selecciona ese plan de energía durante la compilación y las pruebas y recupera el anterior en finally.

## Máximo de versiones

Sin plaga de copias: en todo el flujo rigen estos máximos y la limpieza es automática.

- **Un solo inalterm.prev.exe** junto al instalado, sin variantes .prev.1 ni similares. Al empezar cada instalación se eliminan el .prev y los temporales huérfanos si están libres; si el .prev sigue en uso, se aborta sin tocar instalación ni respaldo y hay que reiniciar inalterm.
- **Un solo respaldo recuperable** por versión registrada: el ejecutable que marca anterior.txt en Tools\Inalterm\Respaldo\<versión>, junto a installed.stamp con el commit y el hash de la última instalación verificada. Tras verificar una instalación se eliminan los respaldos huérfanos de esa versión y las carpetas de respaldo de versiones ya no registradas. Los ajustes guardados en Tools\Inalterm\Respaldo no se tocan. Durante la operación puede coexistir el respaldo nuevo hasta verificarlo; al terminar queda uno.
- **Sin rama de respaldo en Git**: un fast-forward no pierde commits, el anterior queda como antepasado del nuevo.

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

El diseño compacto está aislado en crates/inal-panes/src/compact.rs y crates/inalterm/src/app/compact.rs. Los puntos de conexión están en lib.rs del grupo de paneles y app.rs de la ventana. El motor sí lleva un cambio propio en crates/inal-term/src/engine.rs: la respuesta al modo Win32 9001 según el estado real de entrada. No se alteran el transporte de procesos ni el protocolo de agentes.
