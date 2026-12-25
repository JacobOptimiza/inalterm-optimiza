#requires -Version 7.5
[CmdletBinding()]
param([switch]$Equilibrado,[switch]$SoloPrueba,[switch]$Restaurar)
$ErrorActionPreference='Stop'
$root=Split-Path $PSScriptRoot
$addon=Join-Path $env:LOCALAPPDATA 'rustyfiles-addons\inalterm'
$meta=Get-Content "$addon/installed.json" -Raw | ConvertFrom-Json
$v=$meta.version
if($v -notmatch '^\d+\.\d+\.\d+$' -or $meta.exe -ne 'inalterm.exe'){throw 'Comprueba la instalación de inalterm en RustyFiles.'}
if($Restaurar){ & "$PSScriptRoot/Instalar.ps1" -Version $v -Restaurar;return }
Push-Location $root
try {
    if((git branch --show-current) -ne 'local/compact' -or (git status --porcelain)){throw 'Se necesita local/compact sin cambios pendientes.'}
    if((git remote get-url origin) -ne 'https://github.com/gelenmedya/inalterm.git'){throw 'Origen inesperado'}
    git show-ref --verify --quiet "refs/tags/v$v"
    if($LASTEXITCODE){git fetch origin tag "v$v";if($LASTEXITCODE){throw 'No se encontró la versión oficial'}}
    git merge-base --is-ancestor "v$v" HEAD
    if($LASTEXITCODE){
        # Máximo una rama de respaldo: se borran las anteriores y queda
        # solo respaldo/ultimo, nunca una por versión o por fecha.
        foreach($old in @(git branch --list 'respaldo/*' --format='%(refname:short)')){
            if($old -and $old -ne 'local/compact'){
                git branch -D $old
                if($LASTEXITCODE){throw 'Fallo al borrar la rama de respaldo anterior'}
            }
        }
        git branch 'respaldo/ultimo' HEAD
        if($LASTEXITCODE){throw 'Fallo al guardar la rama'}
        git merge --no-ff --no-edit "v$v"
        if($LASTEXITCODE){git merge --abort;throw 'Conflicto al incorporar la versión oficial. La instalación no se ha tocado.'}
    }
    $manifest=Get-Content Cargo.toml -Raw
    if(!$manifest.Contains('version = "'+$v+'"')){throw 'La versión del código difiere del complemento.'}
    $env:CARGO_TARGET_DIR="$env:TEMP\inal-compact-build"
    $scheme=[regex]::Match((powercfg /getactivescheme | Out-String),'[a-fA-F0-9-]{36}').Value
    try {
        if($Equilibrado -and $scheme){powercfg /setactive SCHEME_BALANCED;if($LASTEXITCODE){throw 'No se pudo cambiar el plan de energia'}}
        cargo build --locked --release -p inalterm
        if($LASTEXITCODE){throw 'Falló la compilación'}
        cargo test --locked --release --workspace
        if($LASTEXITCODE){throw 'Fallaron las pruebas'}
    } finally {if($Equilibrado -and $scheme){powercfg /setactive $scheme;if($LASTEXITCODE){throw 'No se pudo restaurar el plan de energia'}}}
    $bin="$env:CARGO_TARGET_DIR\release\inalterm.exe"
    $profileDir=New-Item -ItemType Directory "$env:TEMP\inal-check-$([guid]::NewGuid())"
    $previous=$env:INALTERM_CONFIG_DIR
    $previousNoHost=$env:INALTERM_NO_HOST
    try{
        $env:INALTERM_CONFIG_DIR=$profileDir.FullName
        $env:INALTERM_NO_HOST='1'
        Copy-Item "$env:APPDATA/inalterm/settings.toml","$env:APPDATA/inalterm/themes" $profileDir.FullName -Recurse
        $proc=Start-Process -FilePath $bin -WindowStyle Hidden -ArgumentList ('--cwd "'+$profileDir.FullName+'"') -PassThru
        if(!('Compact.Window' -as [type])){ & "$PSScriptRoot/Ventana.ps1" }
        $timeout=[DateTime]::UtcNow.AddSeconds(50)
        do {
            Start-Sleep -Milliseconds 500
            $proc.Refresh()
            $handle=[Compact.Window]::Find($proc.Id)
        } until ($proc.HasExited -or $handle -ne [IntPtr]::Zero -or [DateTime]::UtcNow -gt $timeout)
        if($proc.HasExited -or !$proc.Responding -or $proc.Path -ne $bin -or $handle -eq [IntPtr]::Zero){throw 'Error de inicio: sin ventana no se instala nada. Ejecuta -SoloPrueba desde el escritorio.'}
        Start-Sleep 2
        if(![Compact.Window]::PostMessageW($handle,16,0,0)){throw 'No se pudo cerrar la ventana aislada'}
        if(!$proc.WaitForExit(30000)){throw 'La ventana de prueba sigue abierta'}
    } finally {$env:INALTERM_CONFIG_DIR=$previous;$env:INALTERM_NO_HOST=$previousNoHost}
    if(!$SoloPrueba){
        & "$PSScriptRoot/Instalar.ps1" -Version $v -Bin $bin
        $installed=Join-Path $addon "$v\inalterm.exe"
        if((Get-FileHash $installed).Hash -ne (Get-FileHash $bin).Hash){throw 'El ejecutable instalado no coincide con el probado.'}
        $pin=Join-Path $env:APPDATA 'rustyfiles\dock-pins\inalterm.lnk'
        if(Test-Path $pin){
            $shell=New-Object -ComObject WScript.Shell
            $link=$shell.CreateShortcut($pin)
            if($link.TargetPath -ne $installed){$link.TargetPath=$installed;$link.Save()}
        }
        $dockPins=Join-Path $env:APPDATA 'rustyfiles\dock-pins.json'
        if(Test-Path $dockPins){
            $dock=Get-Content $dockPins -Raw | ConvertFrom-Json
            $inalPin=@($dock.pins | Where-Object {$_.name -eq 'Inalterm'}) | Select-Object -First 1
            if($inalPin){
                $inalPin.exe=$installed.ToLowerInvariant()
                if($inalPin.launch -and $inalPin.launch.PSObject.Properties['path']){$inalPin.launch.path=$installed}
                if($inalPin.icon -and $inalPin.icon.PSObject.Properties['path']){$inalPin.icon.path=$installed}
                $json=$dock | ConvertTo-Json -Depth 10
                [System.IO.File]::WriteAllText($dockPins,$json,[System.Text.UTF8Encoding]::new($false))
            }
        }
    }
} finally {Pop-Location}
