source update.nu
def main [--test, --restore, --build] {
    if ([$test $restore $build] | where {|x| $x} | length) > 1 { error make {msg: 'Elige una sola operación.'} }
    run-update $test $restore $build
}
