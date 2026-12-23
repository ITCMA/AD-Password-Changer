<#
.SYNOPSIS
    Baut Password-Changer.exe mit ps2exe. / Builds Password-Changer.exe with ps2exe.

.DESCRIPTION
    Die EXE liest das eingebettete Skript immer als UTF-8. Wurde die Datei als ANSI gespeichert,
    werden aus Umlauten Ersatzzeichen. Dieses Skript wandelt sie vorher in UTF-8 mit BOM um.
    The EXE always reads the embedded script as UTF-8. If the file was saved as ANSI, umlauts
    turn into replacement characters. This script converts it to UTF-8 with BOM first.

    Einmalig / once: Install-Module -Name ps2exe -Scope CurrentUser

.NOTES
    Diese Datei enthaelt absichtlich nur ASCII. / This file is ASCII only on purpose.
#>
param(
    [string]$InputFile,
    [string]$OutputFile,
    [string]$Version = '2.0.0.0'
)
$ErrorActionPreference = 'Stop'
if (-not $InputFile)  { $InputFile  = Join-Path $PSScriptRoot 'Password-Changer.ps1' }
if (-not $OutputFile) { $OutputFile = Join-Path $PSScriptRoot 'Password-Changer.exe' }

if (-not (Get-Command Invoke-ps2exe -ErrorAction SilentlyContinue)) {
    throw 'ps2exe fehlt / is missing: Install-Module -Name ps2exe -Scope CurrentUser'
}

$bytes = [IO.File]::ReadAllBytes($InputFile)
try {
    # Strikt: wirft bei ungueltigem UTF-8 / strict: throws on invalid UTF-8
    $text = (New-Object System.Text.UTF8Encoding($false, $true)).GetString($bytes)
} catch {
    Write-Warning 'Datei ist ANSI-kodiert und wird umgewandelt. / File is ANSI encoded and will be converted.'
    $text = [System.Text.Encoding]::GetEncoding(1252).GetString($bytes)
}
$text = $text.TrimStart([char]0xFEFF)

# Probe: "ae" (Umlaut) muss vorhanden sein, Ersatzzeichen und doppelt kodierter Text nicht.
# Check: the umlaut must be present; replacement characters and double-encoded text must not.
$umlaut = [string][char]0xE4
$garbled = [string][char]0xC3 + [char]0xA4
if ($text.Contains([string][char]0xFFFD) -or $text.Contains($garbled) -or -not $text.Contains("Kennwort ${umlaut}ndern")) {
    throw "Umlaute in $InputFile sind bereits beschaedigt. Bitte die Originaldatei neu kopieren. / Umlauts are already damaged, please copy the original file again."
}

# Umgewandelte Kopie verpacken, das Original bleibt unveraendert. / Package a converted copy, the original stays untouched.
$temp = Join-Path ([IO.Path]::GetTempPath()) ("Password-Changer-{0}.ps1" -f [Guid]::NewGuid())
try {
    [IO.File]::WriteAllText($temp, $text, (New-Object System.Text.UTF8Encoding($true)))
    Invoke-ps2exe -inputFile $temp -outputFile $OutputFile -noConsole -STA `
        -title 'AD Password Changer' -product 'AD Password Changer' -version $Version
} finally {
    Remove-Item -LiteralPath $temp -ErrorAction SilentlyContinue
}
