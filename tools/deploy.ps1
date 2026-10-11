<#
.SYNOPSIS
  Compile CandleSetups.mq5 with MetaEditor and install it into every MT5 terminal on this PC.

.DESCRIPTION
  1. Compiles CandleSetups.mq5 (next to this repo's root) with MetaEditor64.exe.
     Stops if there are compile errors.
  2. Copies CandleSetups.mq5 + CandleSetups.ex5 into MQL5\Indicators of every terminal
     data folder under %APPDATA%\MetaQuotes\Terminal (MT4 folders are skipped automatically,
     they have no MQL5 folder).
  3. Optionally also copies both files to the Documents folder.
  4. Verifies every copy by SHA-256 hash.

  After running it: in each open terminal, Navigator -> right-click Indicators -> Refresh,
  then remove CandleSetups from the chart and add it again.

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File tools\deploy.ps1
.EXAMPLE
  powershell -ExecutionPolicy Bypass -File tools\deploy.ps1 -NoDocuments
#>
param(
    [string]$MetaEditor = "",     # path to MetaEditor64.exe; auto-detected when empty
    [switch]$NoDocuments,         # don't copy to the Documents folder
    [switch]$CompileOnly          # compile, don't install anywhere
)

$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
$src  = Join-Path $root "CandleSetups.mq5"
$ex5  = Join-Path $root "CandleSetups.ex5"

if (-not $MetaEditor) {
    $MetaEditor = Get-ChildItem "C:\Program Files\*\MetaEditor64.exe", "C:\Program Files (x86)\*\MetaEditor64.exe" -ErrorAction SilentlyContinue |
                  Select-Object -First 1 -ExpandProperty FullName
}
if (-not $MetaEditor -or -not (Test-Path $MetaEditor)) { throw "MetaEditor64.exe not found. Pass -MetaEditor <path>." }

# --- compile -----------------------------------------------------------------
$log = Join-Path $env:TEMP "CandleSetups_compile.log"
Remove-Item $log -ErrorAction SilentlyContinue
Start-Process -FilePath $MetaEditor -ArgumentList "/compile:`"$src`"", "/log:`"$log`"" -Wait
$lines  = Get-Content $log -Encoding Unicode
$result = $lines | Select-String "Result:"
Write-Host $result
if ("$result" -notmatch "\b0 errors") {
    $lines | Select-String "error" | ForEach-Object { Write-Host $_ -ForegroundColor Red }
    throw "Compile failed - nothing was installed."
}
$lines | Select-String "warning" | Where-Object { $_ -notmatch "Result:" } | ForEach-Object { Write-Host $_ -ForegroundColor Yellow }
if ($CompileOnly) { return }

# --- install -----------------------------------------------------------------
$targets = @()
foreach ($d in Get-ChildItem (Join-Path $env:APPDATA "MetaQuotes\Terminal") -Directory -ErrorAction SilentlyContinue) {
    $ind = Join-Path $d.FullName "MQL5\Indicators"
    if (Test-Path $ind) {
        $origin = Join-Path $d.FullName "origin.txt"
        $name = if (Test-Path $origin) { Split-Path (Get-Content $origin -TotalCount 1) -Leaf } else { $d.Name }
        $targets += [pscustomobject]@{ Name = $name; Path = $ind }
    }
}
if (-not $NoDocuments) {
    $targets += [pscustomobject]@{ Name = "Documents"; Path = [Environment]::GetFolderPath("MyDocuments") }
}

$hSrc = (Get-FileHash $src).Hash
$hEx5 = (Get-FileHash $ex5).Hash
foreach ($t in $targets) {
    Copy-Item $src, $ex5 $t.Path -Force
    $ok = ((Get-FileHash (Join-Path $t.Path "CandleSetups.mq5")).Hash -eq $hSrc) -and
          ((Get-FileHash (Join-Path $t.Path "CandleSetups.ex5")).Hash -eq $hEx5)
    Write-Host ("{0,-40} {1}" -f $t.Name, $(if ($ok) { "OK" } else { "MISMATCH" })) -ForegroundColor $(if ($ok) { "Green" } else { "Red" })
}
Write-Host "`nNext: in each open terminal, Navigator -> Indicators -> Refresh, then re-add CandleSetups to the chart."
