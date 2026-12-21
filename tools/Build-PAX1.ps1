param(
    [string]$MetaEditor = "${env:ProgramFiles}\MetaTrader 5\MetaEditor64.exe"
)
$ErrorActionPreference = 'Stop'
$editor = (Get-Item -LiteralPath $MetaEditor).FullName
$root = Split-Path -Parent $PSScriptRoot
$logDirectory = Join-Path $root 'build'
New-Item -ItemType Directory -Path $logDirectory -Force | Out-Null

foreach ($entry in @('Experts\PAX1', 'Scripts\PAX1SelfTest', 'Experts\PAX1Qualification',
                    'Scripts\PAX1HistoryProbe', 'Scripts\PAX1IntelligenceTest')) {
    $source = Join-Path $root "MQL5\$entry.mq5"
    $binary = Join-Path $root "MQL5\$entry.ex5"
    $name = Split-Path -Leaf $entry
    $log = Join-Path $logDirectory "$name.log"
    if (Test-Path -LiteralPath $log) { Clear-Content -LiteralPath $log }
    if (Test-Path -LiteralPath $binary) { Remove-Item -LiteralPath $binary }
    $process = Start-Process -FilePath $editor -ArgumentList @("/compile:`"$source`"", "/log:`"$log`"") -WindowStyle Hidden -Wait -PassThru
    if (!(Test-Path -LiteralPath $log)) {
        throw "$name compilation produced no log. MetaEditor exit code $($process.ExitCode)."
    }
    $output = Get-Content -LiteralPath $log -Raw
    Write-Output $output
    if ($output -notmatch 'Result:\s*0 errors,\s*0 warnings' -or !(Test-Path -LiteralPath $binary)) {
        throw "$name failed the clean compilation gate."
    }
}
