const actualizar = path self Actualizar.nu

# La lógica se carga bajo demanda para no ralentizar el inicio de la shell.
export def "inalterm update" [
    --test    # Verifica la release y abre una ventana aislada sin instalar
    --restore # Recupera el respaldo sin conexión
    --build   # Compila y ejecuta las pruebas de Rust explícitamente
] {
    let args = [(if $test { '--test' }) (if $restore { '--restore' }) (if $build { '--build' })] | compact
    ^$nu.current-exe -n $actualizar ...$args
}
