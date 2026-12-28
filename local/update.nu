const repo = 'JacobOptimiza/inalterm-optimiza'
const root = path self ..
const helper_tag = 'helper-v1.0.0'
const helper_sha = 'D8448EBD2541248EFFF6165F301439B3ED5448311B242875E773E4ABE3660416'

def digest [file: path] { open -r $file | hash sha256 | str uppercase }

def checked [] {
    let r = $in
    if $r.exit_code != 0 { error make {msg: $"Error externo ($r.exit_code): ($r.stderr | str trim)"} }
    $r.stdout | str trim
}

# Never export a Git credential to the terminal, the probe or the build.
def --wrapped github [...args: string] {
    $env.GH_HOST = 'github.com'
    let cfg = $env.GH_CONFIG_DIR? | default ($env.APPDATA | path join 'GitHub CLI')
    if ($env.GH_TOKEN? | is-empty) and ($env.GITHUB_TOKEN? | is-empty) and not ($cfg | path join hosts.yml | path exists) {
        $env.GCM_INTERACTIVE = 'never'
        $env.GIT_TERMINAL_PROMPT = '0'
        let result = ("protocol=https\nhost=github.com\n\n" | ^git credential fill | complete)
        if $result.exit_code != 0 { error make {msg: 'Ejecuta gh auth login para GitHub.com.'} }
        let token = $result.stdout | lines | where {|line| $line | str starts-with 'password=' } | first | str substring 9..
        $env.GH_TOKEN = $token
    }
    ^gh ...$args | complete
}

def helper [tmp: path] {
    let cache = $env.LOCALAPPDATA | path join inalterm-optimiza $helper_tag
    let exe = $cache | path join inal-check.exe
    if ($exe | path exists) and (digest $exe) == $helper_sha { return $exe }
    let fresh = $tmp | path join inal-check.exe
    github "release" "download" $helper_tag -R $repo -p inal-check.exe -D $tmp | checked | ignore
    if (digest $fresh) != $helper_sha { error make {msg: 'SHA-256 del verificador incorrecto.'} }
    github "attestation" "verify" $fresh -R $repo --signer-workflow $"($repo)/.github/workflows/inal-check.yml" --source-ref $"refs/tags/($helper_tag)" | checked | ignore
    mkdir $cache
    cp -f $fresh $exe
    if (digest $exe) != $helper_sha { error make {msg: 'Error al guardar el verificador.'} }
    $exe
}

def version [addon: path] {
    let meta = open ($addon | path join installed.json)
    if $meta.exe != 'inalterm.exe' or $meta.version !~ '^\d+\.\d+\.\d+$' { error make {msg: 'Registro de Inalterm inválido.'} }
    $meta.version
}

def clean [] {
    if (^git status --porcelain | complete | checked) != '' { error make {msg: 'El árbol de Git tiene cambios locales.'} }
}

def latest [v: string] {
    let prefix = $"opt-($v)-"
    let list = (github api --paginate $"repos/($repo)/releases?per_page=100" --jq '.[] | select(.draft == false and .prerelease == false) | .tag_name' | checked)
    let ns = $list | lines | where {|t| $t | str starts-with $prefix } | each {|t| $t | str replace $prefix '' } | where {|n| $n =~ '^[1-9][0-9]*$' } | into int | sort
    if ($ns | is-empty) { error make {msg: $"Sin release compatible con ($v)."} }
    $"($prefix)($ns | last)"
}

def sync-source [v: string, build: bool] {
    let branch = ^git branch --show-current | complete | checked
    let remote = match $branch {
        'local/compact' => 'fork'
        'optimiza' => 'origin'
        _ => {error make {msg: 'Usa local/compact o un clon de optimiza.'}}
    }
    let url = ^git remote get-url $remote | complete | checked
    if ($url | str replace --regex '\.git$' '') != $"https://github.com/($repo)" { error make {msg: 'Remoto inesperado.'} }
    let head = ^git rev-parse HEAD | complete | checked
    let results = ([refs tag] | par-each {|job|
        if $job == 'refs' {
            let refs = ^git ls-remote $remote refs/heads/optimiza $"refs/tags/opt-($v)-*" | complete | checked
            {refs: $refs}
        } else { {tag: (if $build { '' } else { latest $v })} }
    } | reduce {|a,b| $a | merge $b })
    let refs = $results.refs | lines | split column (char tab) hash ref
    let target = $refs | where ref == 'refs/heads/optimiza' | get 0.hash
    if $target != $head {
        ^git fetch -q --no-tags $remote optimiza | complete | checked | ignore
        ^git merge-base --is-ancestor HEAD $target | complete | checked | ignore
        let toml = ^git show $"($target):Cargo.toml" | complete | checked | from toml
        if $toml.workspace.package.version != $v { error make {msg: 'Versión del repositorio incompatible.'} }
        let changed = ^git diff --name-only $head $target -- local | complete | checked
        ^git merge --ff-only $target | complete | checked | ignore
        if $changed != '' { return {reload: true} }
    }
    let tag = $results.tag
    let id = if $build { $target } else { $refs | where ref == $"refs/tags/($tag)" | get 0.hash }
    {reload: false, head: $target, id: $id, tag: $tag}
}

def download [tmp: path, tag: string] {
    let name = $"inalterm-optimiza-($tag | str substring 4..)-x64.zip"
    let zip = $tmp | path join $name
    let result = (github "release" "download" $tag -R $repo -p $name -p $"($name).sha256" -D $tmp)
    if $result.exit_code != 0 { error make {msg: $result.stderr} }
    if (open -r $"($zip).sha256" | str trim | str lowercase) != $"(digest $zip | str lowercase)  ($name)" {
        error make {msg: 'SHA-256 incorrecto.'}
    }
    let result = (github "attestation" "verify" $zip -R $repo --signer-workflow $"($repo)/.github/workflows/optimiza-release.yml" --source-ref $"refs/tags/($tag)")
    if $result.exit_code != 0 { error make {msg: $result.stderr} }
    let tar = $env.SystemRoot | path join System32 tar.exe
    let result = (^$tar -xf $zip -C $tmp inalterm.exe | complete)
    if $result.exit_code != 0 { error make {msg: $result.stderr} }
    $tmp | path join inalterm.exe
}

def install [exe: path, bin: path, save: path, before: string, after: string] {
    if $before == $after { return }
    mkdir $save
    let prev = $exe | path dirname | path join inalterm.prev.exe
    let backup = $save | path join $"($before).exe"
    let marker = $save | path join anterior.txt
    let stage = $"($exe).(random uuid).tmp"
    if ($prev | path exists) { rm $prev }
    if not ($backup | path exists) { cp $exe $backup }
    if (digest $backup) != $before { error make {msg: 'Respaldo incorrecto.'} }
    try {
        cp $bin $stage
        if (digest $stage) != $after or (digest $exe) != $before { error make {msg: 'Cambio concurrente.'} }
        mv $exe $prev
        try {
            mv $stage $exe
            if (digest $exe) != $after { error make {msg: 'Instalación incorrecta.'} }
            $before | save -f $marker
        } catch {|err|
            if ($exe | path exists) { mv $exe $stage }
            mv $prev $exe
            error make {msg: $err.msg}
        }
        try { rm $prev } catch { print 'La sesión anterior sigue abierta. Se conservará hasta la siguiente actualización.' }
        for f in (ls $save | where type == file | get name) {
            if ($f | path basename) =~ '^[A-F0-9]{64}\.exe$' and ($f | path basename) != $"($before).exe" { try { rm $f } }
        }
    } catch {|err|
        rm -f $stage
        error make {msg: $err.msg}
    }
}

def pins [tool: path, exe: path] {
    let dir = $env.APPDATA | path join rustyfiles
    let link = $dir | path join dock-pins inalterm.lnk
    if ($link | path exists) { ^$tool pin $exe $link | complete | checked | ignore }
    let file = $dir | path join dock-pins.json
    if not ($file | path exists) { return }
    let raw = open -r $file
    let doc = $raw | from json
    let pins = $doc.pins | each {|pin|
        if $pin.name? != 'Inalterm' { return $pin }
        mut item = $pin | upsert exe ($exe | str lowercase)
        if $item.launch.path? != null { $item = $item | update launch.path $exe }
        if $item.icon.path? != null { $item = $item | update icon.path $exe }
        $item
    }
    if $pins != $doc.pins {
        let tmp = $"($file).(random uuid).tmp"
        $doc | update pins $pins | to json --indent 2 | save $tmp
        if (open -r $file) != $raw { rm $tmp; error make {msg: 'El dock cambió. Reintenta.'} }
        mv -f $tmp $file
    }
}

def run-update [test: bool, restore: bool, build: bool] {
    if $nu.os-info.name != 'windows' or $nu.os-info.arch != 'x86_64' { error make {msg: 'Solo Windows x64.'} }
    let addon = $env.LOCALAPPDATA | path join rustyfiles-addons inalterm
    let v = version $addon
    let dir = $addon | path join $v
    let exe = $dir | path join inalterm.exe
    let save = $env.USERPROFILE | path join Tools Inalterm Respaldo $v
    let stamp = $save | path join installed.stamp
    let before = digest $exe
    if $restore {
        let hash = open -r ($save | path join anterior.txt) | str trim
        if $hash !~ '^[A-F0-9]{64}$' { error make {msg: 'Marca incorrecta.'} }
        let backup = $save | path join $"($hash).exe"
        if (digest $backup) != $hash { error make {msg: 'Respaldo modificado.'} }
        install $exe $backup $save $before $hash
        print 'Respaldo restaurado.'
        return
    }
    cd $root
    clean
    let info = if $test { {reload: false, tag: (latest $v)} } else { sync-source $v $build }
    if $info.reload {
        if ($env.INALTERM_NU_RELOAD? | is-not-empty) { error make {msg: 'Los scripts han vuelto a cambiar.'} }
        let args = if $build { [--build] } else { [] }
        $env.INALTERM_NU_RELOAD = '1'
        ^$nu.current-exe -n local/Actualizar.nu ...$args
        return
    }
    if not $test {
        if (open Cargo.toml).workspace.package.version != $v { error make {msg: 'Versión incompatible.'} }
        if ($stamp | path exists) and (open -r $stamp | str trim) == $"($info.id) ($before)" {
            print 'Ya al día.'
            return
        }
    }
    let tmp = mktemp -d
    try {
        let tool = helper $tmp
        let bin = if $build {
            $env.CARGO_TARGET_DIR = $env.TEMP | path join inal-compact-build
            ^cargo build --locked --release -p inalterm
            ^cargo test --locked --release --workspace
            $env.CARGO_TARGET_DIR | path join release inalterm.exe
        } else {
            for file in [conpty.dll OpenConsole.exe] { cp ($dir | path join $file) $tmp }
            download $tmp $info.tag
        }
        let after = digest $bin
        let profile = $tmp | path join profile
        mkdir $profile
        let settings = $env.APPDATA | path join inalterm
        for file in [settings.toml themes] {
            let path = $settings | path join $file
            if ($path | path exists) { cp -r $path $profile }
        }
        ^$tool probe $bin $profile | complete | checked | ignore
        if not $test {
            clean
            if (version $addon) != $v or (^git rev-parse HEAD | complete | checked) != $info.head or (digest $exe) != $before { error make {msg: 'La instalación cambió durante la prueba.'} }
            install $exe $bin $save $before $after
            pins $tool $exe
            mkdir $save
            $"($info.id) ($after)" | save -f $stamp
            print 'Instalación verificada. Las sesiones abiertas mantienen su versión.'
        } else { print $"Verificado ($info.tag) ($after)" }
    } catch {|err|
        rm -rf $tmp
        error make {msg: $err.msg}
    }
    rm -rf $tmp
}
