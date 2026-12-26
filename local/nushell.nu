# Comando para nushell: copia este bloque en tu config.nu (o haz source de este archivo).
# Actualiza el fork compacto de inalterm.
def "inalterm update" [
    --test     # Validar sin instalar
    --restore  # Restaurar la version oficial
] {
    if $test and $restore {
        error make { msg: "--test y --restore son incompatibles" }
    }
    let args = if $test { ["-SoloPrueba"] } else if $restore { ["-Restaurar"] } else { [] }
    ^pwsh -NoLogo -NoProfile -File ($env.USERPROFILE | path join "programacion" "inalterm" "local" "Actualizar.ps1") ...$args
}
