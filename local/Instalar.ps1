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
$backup=Join-Path $save "$before.exe"
if(!(Test-Path $backup)){Copy-Item -LiteralPath $exe -Destination $backup}
if((Get-FileHash $backup).Hash -ne $before){throw 'Error al verificar respaldo'}
Copy-Item -LiteralPath $Bin -Destination $temp
try {
    if((Get-FileHash $temp).Hash -ne $after -or (Get-FileHash $exe).Hash -ne $before){throw 'La instalación cambió o la copia falló.'}
    [IO.File]::Replace($temp,$exe,"$temp.old")
    if((Get-FileHash $exe).Hash -ne $after){
        [IO.File]::Replace("$temp.old",$exe,"$temp.failed")
        throw 'No coincide la copia instalada.'
    }
    $before | Set-Content "$save/anterior.txt"
    Remove-Item -LiteralPath "$temp.old" -ErrorAction Continue
} finally {if(Test-Path -LiteralPath $temp){Remove-Item -LiteralPath $temp}}
Write-Host "Instalado $exe. Respaldo $backup"
