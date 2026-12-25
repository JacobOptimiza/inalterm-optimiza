#requires -Version 7.5
[CmdletBinding()]
param([Parameter(Mandatory)][ValidatePattern('^\d+\.\d+\.\d+$')][string]$Version,[string]$Bin,[switch]$Restaurar)
$ErrorActionPreference='Stop'
$addon=Join-Path $env:LOCALAPPDATA 'rustyfiles-addons\inalterm'
$meta=Get-Content "$addon/installed.json" -Raw | ConvertFrom-Json
if($meta.version -ne $Version -or $meta.exe -ne 'inalterm.exe'){throw 'Cambió la versión del complemento.'}
$exe=Join-Path $addon "$Version\inalterm.exe"
$save=Join-Path $HOME "Tools\Inalterm\Respaldo\$Version"
[IO.Directory]::CreateDirectory($save)|Out-Null
if($Restaurar){
    $hash=(Get-Content "$save/anterior.txt" -Raw).Trim()
    if($hash -notmatch '^[0-9A-F]{64}$' -or (Get-FileHash "$save/$hash.exe").Hash -ne $hash){throw 'Respaldo incorrecto'}
    $Bin="$save/$hash.exe"
}
$before=(Get-FileHash $exe).Hash
$after=(Get-FileHash $Bin).Hash
if($after -eq $before){Write-Host 'Ya está instalada esa compilación.';return}
$temp="$exe.$([guid]::NewGuid()).tmp"
$prev=Join-Path (Split-Path $exe) 'inalterm.prev.exe'
function Remove-PrevIfFree {
    if(Test-Path -LiteralPath $prev){
        try { Remove-Item -LiteralPath $prev -Force -ErrorAction Stop } catch {}
    }
}
$backup=Join-Path $save "$before.exe"
if(!(Test-Path $backup)){Copy-Item -LiteralPath $exe -Destination $backup}
if((Get-FileHash $backup).Hash -ne $before){throw 'Error al verificar respaldo'}
Copy-Item -LiteralPath $Bin -Destination $temp
$renamed=$false
try {
    if((Get-FileHash $temp).Hash -ne $after -or (Get-FileHash $exe).Hash -ne $before){throw 'La instalación cambió o la copia falló.'}
    Remove-PrevIfFree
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
    if(Test-Path -LiteralPath "$temp.old"){Remove-Item -LiteralPath "$temp.old" -ErrorAction SilentlyContinue}
    if($renamed){
        Write-Host 'El exe anterior estaba en uso y queda como inalterm.prev.exe. Reinicia inalterm para usar la nueva versión; el .prev se limpiará en la próxima instalación.'
    } else {
        Remove-PrevIfFree
    }
} finally {if(Test-Path -LiteralPath $temp){Remove-Item -LiteralPath $temp -ErrorAction SilentlyContinue}}
Write-Host "Instalado $exe. Respaldo $backup"
