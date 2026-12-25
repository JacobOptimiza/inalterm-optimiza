#requires -Version 7.5
[CmdletBinding()]
param([Parameter(Mandatory)][ValidatePattern('^\d+\.\d+\.\d+$')][string]$Version,[string]$Bin,[switch]$Restaurar)
$ErrorActionPreference='Stop'
# Estrategia de máximo de versiones (sin plaga):
# - Como máximo un inalterm.prev.exe junto al instalado, sin variantes.
# - Como máximo un respaldo recuperable por versión registrada: el que
#   marca anterior.txt en Tools\Inalterm\Respaldo\<versión>.
# - Las carpetas de respaldo de versiones ya no registradas se eliminan
#   tras una instalación verificada (los ajustes guardados no se tocan).
$addon=Join-Path $env:LOCALAPPDATA 'rustyfiles-addons\inalterm'
$meta=Get-Content "$addon/installed.json" -Raw | ConvertFrom-Json
if($meta.version -ne $Version -or $meta.exe -ne 'inalterm.exe'){throw 'Cambió la versión del complemento.'}
$exe=Join-Path $addon "$Version\inalterm.exe"
$saveRoot=Join-Path $HOME 'Tools\Inalterm\Respaldo'
$save=Join-Path $saveRoot $Version
[IO.Directory]::CreateDirectory($save)|Out-Null
$prev=Join-Path (Split-Path $exe) 'inalterm.prev.exe'
function Remove-IfFree([string]$Path) {
    if(!(Test-Path -LiteralPath $Path)){return $true}
    try { Remove-Item -LiteralPath $Path -Recurse -Force -ErrorAction Stop } catch { return $false }
    return !(Test-Path -LiteralPath $Path)
}
function Assert-PrevSlotFree {
    # Antes de tocar instalación o respaldo: limpia el .prev y cualquier
    # variante o temporal huérfano. Si alguno sigue en uso, aborta sin
    # tocar nada; nunca se crea un segundo .prev.
    $dir=Split-Path $exe
    $strays=@(Get-ChildItem -LiteralPath $dir -File -ErrorAction SilentlyContinue |
        Where-Object { $_.Name -like 'inalterm.prev*.exe' -or $_.Name -like 'inalterm.exe.*.tmp*' })
    foreach($stray in $strays){
        if(!(Remove-IfFree $stray.FullName)){
            throw "$($stray.Name) sigue en uso. Reinicia inalterm y reintenta; no se ha tocado la instalación ni el respaldo."
        }
    }
}
function Prune-Backups {
    # Solo tras verificar la instalación: queda el respaldo marcado por
    # anterior.txt y se eliminan huérfanos de esta versión y carpetas de
    # versiones ya no registradas. Nunca se borra el marcado ni el instalado.
    $marker=Join-Path $save 'anterior.txt'
    $keep=$null
    if(Test-Path -LiteralPath $marker){$keep=((Get-Content $marker -Raw).Trim()+'.exe')}
    foreach($file in @(Get-ChildItem -LiteralPath $save -File -Filter '*.exe' -ErrorAction SilentlyContinue)){
        if($file.Name -ne $keep -and !(Remove-IfFree $file.FullName)){
            Write-Warning "No se pudo eliminar el respaldo huérfano $($file.Name); se reintentará en la próxima instalación."
        }
    }
    foreach($dir in @(Get-ChildItem -LiteralPath $saveRoot -Directory -ErrorAction SilentlyContinue)){
        if($dir.Name -match '^\d+\.\d+\.\d+$' -and $dir.Name -ne $Version -and !(Remove-IfFree $dir.FullName)){
            Write-Warning "No se pudo eliminar el respaldo de la versión antigua $($dir.Name); se reintentará en la próxima instalación."
        }
    }
}
if($Restaurar){
    $hash=(Get-Content "$save/anterior.txt" -Raw).Trim()
    if($hash -notmatch '^[0-9A-F]{64}$' -or (Get-FileHash "$save/$hash.exe").Hash -ne $hash){throw 'Respaldo incorrecto'}
    $Bin="$save/$hash.exe"
}
$before=(Get-FileHash $exe).Hash
$after=(Get-FileHash $Bin).Hash
Assert-PrevSlotFree
if($after -eq $before){
    Prune-Backups
    Write-Host 'Ya está instalada esa compilación.'
    return
}
$temp="$exe.$([guid]::NewGuid()).tmp"
$backup=Join-Path $save "$before.exe"
if(!(Test-Path $backup)){Copy-Item -LiteralPath $exe -Destination $backup}
if((Get-FileHash $backup).Hash -ne $before){throw 'Error al verificar respaldo'}
Copy-Item -LiteralPath $Bin -Destination $temp
$renamed=$false
try {
    if((Get-FileHash $temp).Hash -ne $after -or (Get-FileHash $exe).Hash -ne $before){throw 'La instalación cambió o la copia falló.'}
    try {
        [IO.File]::Replace($temp,$exe,"$temp.old")
        if((Get-FileHash $exe).Hash -ne $after){
            [IO.File]::Replace("$temp.old",$exe,"$temp.failed")
            throw 'No coincide la copia instalada.'
        }
    } catch {
        # Probablemente el exe está en uso (lanzado desde el propio inalterm).
        # Windows suele permitir renombrar un exe en ejecución: se aparta a
        # inalterm.prev.exe y se coloca el nuevo con el nombre original.
        # Nunca se cierra el proceso. Si algo falla, se restaura el nombre.
        if($renamed){throw}
        if(!(Test-Path -LiteralPath $temp) -or (Get-FileHash $temp).Hash -ne $after -or !(Test-Path -LiteralPath $exe) -or (Get-FileHash $exe).Hash -ne $before){throw}
        if(Test-Path -LiteralPath $prev){throw 'inalterm.prev.exe sigue en uso. Reinicia inalterm y reintenta.'}
        Move-Item -LiteralPath $exe -Destination $prev
        $renamed=$true
        try {
            Move-Item -LiteralPath $temp -Destination $exe
            if((Get-FileHash $exe).Hash -ne $after){throw 'No coincide la copia instalada.'}
        } catch {
            if(Test-Path -LiteralPath $exe){Remove-Item -LiteralPath $exe -Force -ErrorAction SilentlyContinue}
            Move-Item -LiteralPath $prev -Destination $exe
            $renamed=$false
            throw
        }
    }
    $before | Set-Content "$save/anterior.txt"
    if(Test-Path -LiteralPath "$temp.old"){Remove-IfFree "$temp.old"|Out-Null}
    if(Test-Path -LiteralPath "$temp.failed"){Remove-IfFree "$temp.failed"|Out-Null}
    Prune-Backups
    if($renamed){
        Write-Host 'El exe anterior estaba en uso y queda como inalterm.prev.exe. Reinicia inalterm para usar la nueva versión; el .prev se limpiará en la próxima instalación.'
    }
} finally {if(Test-Path -LiteralPath $temp){Remove-Item -LiteralPath $temp -ErrorAction SilentlyContinue}}
Write-Host "Instalado $exe. Respaldo $backup"
