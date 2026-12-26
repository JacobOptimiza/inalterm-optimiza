#requires -Version 7.5
[CmdletBinding()]
param([switch]$Equilibrado,[switch]$SoloPrueba,[switch]$Restaurar,[switch]$Compilar)
$ErrorActionPreference='Stop'
$root=Split-Path $PSScriptRoot
$addon=Join-Path $env:LOCALAPPDATA 'rustyfiles-addons\inalterm'
$meta=Get-Content "$addon/installed.json" -Raw | ConvertFrom-Json
$v=$meta.version
if($v -notmatch '^\d+\.\d+\.\d+$' -or $meta.exe -ne 'inalterm.exe'){throw 'Comprueba la instalación de inalterm en RustyFiles.'}
if($Restaurar){ & "$PSScriptRoot/Instalar.ps1" -Version $v -Restaurar;return }
Push-Location $root
try {
    if((!$SoloPrueba -and (git branch --show-current) -ne 'local/compact') -or (git status --porcelain)){throw 'Se necesita el árbol limpio y, para instalar, la rama local/compact.'}
    # El repo es la fuente de verdad: el update sincroniza lo local desde
    # fork/optimiza y nunca integra upstream ni hace push. La integración
    # de una versión oficial nueva se hace antes, en la fase repo.
    if(!$SoloPrueba){
        if((git remote get-url fork) -notmatch '^https://github\.com/JacobOptimiza/inalterm-optimiza(\.git)?$'){throw 'Remoto fork inesperado'}
        git fetch --quiet --no-tags fork optimiza
        if($LASTEXITCODE){throw 'No se pudo consultar el repo'}
        $target=git rev-parse fork/optimiza
        if($LASTEXITCODE){throw 'No se pudo resolver fork/optimiza'}
        git merge-base --is-ancestor HEAD $target
        if($LASTEXITCODE){throw 'Hay commits locales que no están en el repo. No se ha tocado nada.'}
        $toml=git show "${target}:Cargo.toml" | Out-String
        $repoV=[regex]::Match($toml,'(?m)^version\s*=\s*"([^"]+)"').Groups[1].Value
        if($repoV -ne $v){throw "Repo $repoV, complemento $v. Actualiza el que vaya atrás."}
        $old=git rev-parse HEAD
        git log --oneline "HEAD..$target"
        git merge --ff-only $target
        if($LASTEXITCODE){throw 'No es posible el fast-forward'}
        if((git rev-parse HEAD) -ne $target){throw 'HEAD no coincide con el repo tras sincronizar'}
        if(git diff --name-only $old HEAD -- local){
            if($env:INALTERM_UPDATE_RELAUNCHED){throw 'Los scripts volvieron a cambiar al sincronizar. Ejecuta de nuevo inalterm update.'}
            $env:INALTERM_UPDATE_RELAUNCHED='1'
            & $PSCommandPath @PSBoundParameters
            return
        }
    }
    $head=git rev-parse HEAD
    $mark=Join-Path $HOME "Tools\Inalterm\Respaldo\$v\installed.stamp"
    $installed=Join-Path $addon "$v\inalterm.exe"
    $manifest=Get-Content Cargo.toml -Raw
    if(!$manifest.Contains('version = "'+$v+'"')){if($SoloPrueba){Write-Warning 'La versión del código difiere del complemento.'}else{throw 'La versión del código difiere del complemento.'}}
    $downloadDir=$null
    if(!$SoloPrueba -and !$Compilar){
        # Camino normal: descargar la release opt-<version>-N mas reciente,
        # verificada por SHA-256 y attestation. Sin fallback a compilar.
        if(!(Get-Command gh -ErrorAction SilentlyContinue)){throw 'Falta GitHub CLI (gh). Instálalo o usa -Compilar.'}
        $tags=@(gh api repos/JacobOptimiza/inalterm-optimiza/releases --jq '.[].tag_name' | Where-Object {$_ -match "^opt-$([regex]::Escape($v))-(\d+)$"} | Sort-Object {[int]($_ -replace '.*-','')})
        if($LASTEXITCODE -or !$tags){throw "No hay release opt-$v-N publicada. No se compila como fallback, usa -Compilar si quieres."}
        $tag=$tags[-1]
        $head=(git ls-remote fork "refs/tags/$tag^{}" "refs/tags/$tag" | Select-Object -First 1) -split '\s+' | Select-Object -First 1
        if(!$head){throw "No se pudo resolver la etiqueta $tag"}
        if((Test-Path $mark) -and (Test-Path $installed) -and "$(Get-Content $mark -Raw)".Trim() -eq "$head $((Get-FileHash $installed).Hash)"){Write-Host 'Ya al día';return}
        $downloadDir=New-Item -ItemType Directory "$env:TEMP\inal-download-$([guid]::NewGuid())"
        $zipName="inalterm-optimiza-$v-$($tag -replace '.*-','')-x64.zip"
        gh release download $tag -R JacobOptimiza/inalterm-optimiza -p $zipName -p "$zipName.sha256" -D $downloadDir.FullName
        if($LASTEXITCODE){throw 'Falló la descarga de la release'}
        $zip=Join-Path $downloadDir.FullName $zipName
        $expected=((Get-Content "$zip.sha256" -Raw).Trim() -split '\s+')[0]
        if((Get-FileHash $zip).Hash.ToLowerInvariant() -ne $expected.ToLowerInvariant()){throw 'El SHA-256 de la descarga no coincide'}
        gh attestation verify $zip -R JacobOptimiza/inalterm-optimiza --signer-workflow JacobOptimiza/inalterm-optimiza/.github/workflows/optimiza-release.yml --source-ref "refs/tags/$tag"
        if($LASTEXITCODE){throw 'La attestation de la descarga no es válida'}
        Expand-Archive -LiteralPath $zip -DestinationPath $downloadDir.FullName -Force
        # Probar exactamente la combinacion que quedara instalada: exe de la
        # release con las DLL del complemento registrado.
        Copy-Item (Join-Path $addon "$v\conpty.dll"),(Join-Path $addon "$v\OpenConsole.exe") $downloadDir.FullName -Force
        $bin=Join-Path $downloadDir.FullName 'inalterm.exe'
    } else {
    if(!$SoloPrueba -and (Test-Path $mark) -and (Test-Path $installed) -and "$(Get-Content $mark -Raw)".Trim() -eq "$head $((Get-FileHash $installed).Hash)"){Write-Host 'Ya al día';return}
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
    }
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
        if((git status --porcelain)){throw 'El código cambió durante la prueba'}
        $metaNow=Get-Content "$addon/installed.json" -Raw | ConvertFrom-Json
        if($metaNow.version -ne $v -or $metaNow.exe -ne 'inalterm.exe'){throw 'El complemento registrado cambió durante la prueba'}
        & "$PSScriptRoot/Instalar.ps1" -Version $v -Bin $bin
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
                $tmp="$dockPins.tmp"
                [System.IO.File]::WriteAllText($tmp,$json,[System.Text.UTF8Encoding]::new($false))
                [System.IO.File]::Move($tmp,$dockPins,$true)
            }
        }
        try {
            New-Item -ItemType Directory (Split-Path $mark) -Force | Out-Null
            "$head $((Get-FileHash $installed).Hash)" | Set-Content $mark
        } catch { Write-Warning "Instalado, pero no se guardó la marca: $($_.Exception.Message)" }
    }
} finally {Pop-Location}
