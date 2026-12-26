const actualizar = path self Actualizar.ps1

# Actualiza el fork local de inalterm descargando la release verificada
export def "inalterm update" [
    --test    # Compila y prueba sin instalar
    --restore # Vuelve al ejecutable anterior
    --build   # Compila en local en vez de descargar
] {
    if ([$test $restore $build] | where {|x| $x} | length) > 1 { error make {msg: "Usa solo uno de --test, --restore o --build"} }
    let switches = [(if $test { "-SoloPrueba" }) (if $restore { "-Restaurar" }) (if $build { "-Compilar" })] | compact
    ^pwsh -NoLogo -NoProfile -File $actualizar ...$switches
}
