# Example: decrypts one backup made by backup-agent.example.ps1.
# Asks for the age private key, hidden as you type. The key goes straight to age and is never saved.
# The output contains secrets: delete it when you are finished.
#Requires -Version 7.1
param(
    [Parameter(Mandatory)][string]$Encrypted,   # the .tar.gz.age file
    [Parameter(Mandatory)][string]$OutFolder,
    [string]$AgeExe = 'age'
)
$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $false

New-Item -ItemType Directory -Force $OutFolder | Out-Null
$out = Join-Path $OutFolder ((Split-Path $Encrypted -Leaf) -replace '\.age$', '')
if (Test-Path -LiteralPath $out) { throw "$out already exists." }

$key = (Read-Host 'Paste your age private key (hidden), then press Enter' -MaskInput).Trim()
if ($key -notlike 'AGE-SECRET-KEY-*') { $key = $null; throw 'That does not look like an age private key. Nothing was decrypted.' }
$key | & $AgeExe -d -i - -o $out $Encrypted
$code = $LASTEXITCODE
$key = $null
if ($code -ne 0) { throw "age could not decrypt the backup (exit code $code)." }
"DECRYPTED OK: $out"
