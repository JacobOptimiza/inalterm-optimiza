const actualizar = path self Actualizar.ps1

# Actualiza el fork local de inalterm desde el repo
export def "inalterm update" [
    --test    # Compila y prueba sin instalar
    --restore # Vuelve al ejecutable anterior
] {
    if $test and $restore { error make {msg: "Usa --test o --restore, no ambos"} }
    let switches = [(if $test { "-SoloPrueba" }) (if $restore { "-Restaurar" })] | compact
    ^pwsh -NoLogo -NoProfile -File $actualizar ...$switches
}
