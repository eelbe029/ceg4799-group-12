# M8 / T10 (Windows) : construit, prouve et execute le moniteur et son banc
# d'essai, en gardant chaque sortie d'outil et les temps de preuve.
# Pendant Linux : build_prove_run.sh. Comparaison : python compare.py
#
# Prerequis : GNAT, gprbuild et GNATprove installes par Alire et dans le PATH
# (dans un terminal « alr » : alr toolchain --select, ou ouvrir la console
# depuis un crate Alire). Python 3 dans le PATH.
# Usage : powershell -ExecutionPolicy Bypass -File projet\moniteur\portage\build_prove_run.ps1
# Sorties : projet\moniteur\traces\windows\{*.txt, resume.json}

$ErrorActionPreference = "Continue"
$Root = Split-Path -Parent $PSScriptRoot          # projet\moniteur
$Out  = Join-Path $Root "traces\windows"
New-Item -ItemType Directory -Force $Out | Out-Null
$ProveGprs = @("decision\decision.gpr", "monitor\monitor.gpr")
$script:Fail = 0

function Run-Logged([string]$File, [string]$Exe, [string[]]$ArgList) {
    $f = Join-Path $Out $File
    "`$ $Exe $($ArgList -join ' ')" | Out-File -Encoding utf8 $f
    $output = & $Exe @ArgList 2>&1 | ForEach-Object { "$_" }
    $rc = $LASTEXITCODE
    $output | Out-File -Encoding utf8 -Append $f
    "[code de sortie : $rc]" | Out-File -Encoding utf8 -Append $f
    if ($rc -ne 0) { Write-Host "  ECHEC : $Exe $($ArgList -join ' ') (voir traces\windows\$File)"; $script:Fail = 1 }
}

function Tool-Version([string]$Exe, [int]$Lines = 1) {
    try { (& $Exe --version 2>&1 | Select-Object -First $Lines | ForEach-Object { "$_" }) -join " / " }
    catch { "$Exe introuvable" }
}

$versions = @(
    "# $(Get-Date -Format s)",
    "$((Get-CimInstance Win32_OperatingSystem).Caption) $([Environment]::OSVersion.Version)",
    (Tool-Version "gnat"), (Tool-Version "gprbuild"), (Tool-Version "gnatprove" 2),
    (Tool-Version "gcc"), (Tool-Version "python")
)
$versions | Out-File -Encoding utf8 (Join-Path $Out "versions.txt")
$versions | ForEach-Object { Write-Host $_ }

$flow = @{}; $prove = @{}; $total = @{}
foreach ($gpr in $ProveGprs) {
    $name = [IO.Path]::GetFileNameWithoutExtension($gpr)
    $path = Join-Path $Root $gpr
    if (-not (Test-Path $path)) { Write-Host "== $gpr absent, saute"; $script:Fail = 1; continue }
    Write-Host "== $name"
    Run-Logged "${name}_build.txt" "gprbuild" @("-P", $path)
    # Sur certaines installations Windows (GNATprove via Alire deplace hors de
    # son dossier d'extraction d'origine), la decouverte automatique du runtime
    # echoue ("cannot locate file system.ads"). On pointe explicitement vers le
    # runtime embarque de GNATprove si la variable d'environnement est definie.
    $rtsArgs = @()
    if ($env:GNATPROVE_RTS) { $rtsArgs = @("--RTS=$($env:GNATPROVE_RTS)") }
    $t = Measure-Command { Run-Logged "${name}_flow.txt" "gnatprove" (@("-P", $path, "--mode=flow", "--report=all", "-j0") + $rtsArgs) }
    $flow[$name] = [math]::Round($t.TotalSeconds, 2)
    $t = Measure-Command { Run-Logged "${name}_prove.txt" "gnatprove" (@("-P", $path, "--mode=prove", "--level=2", "--report=all", "-j0") + $rtsArgs) }
    $prove[$name] = [math]::Round($t.TotalSeconds, 2)
    $report = Join-Path (Split-Path $path) "obj\gnatprove\gnatprove.out"
    $line = if (Test-Path $report) { Select-String -Path $report -Pattern '^Total' | Select-Object -First 1 } else { $null }
    $total[$name] = if ($line) { ($line.Line -replace '\s+', ' ') } else { "rapport introuvable" }
    Write-Host "   flow $($flow[$name]) s, prove $($prove[$name]) s : $($total[$name])"
}

Write-Host "== harnais"
Run-Logged "harnais_build.txt" "gprbuild" @("-P", (Join-Path $Root "harnais\harnais.gpr"))
$res = & python -I (Join-Path $Root "harnais\run_harness.py") --traces $Out 2>&1 | ForEach-Object { "$_" }
$rc = $LASTEXITCODE
$res | Out-File -Encoding utf8 (Join-Path $Out "harnais_resultat.txt")
$res | ForEach-Object { Write-Host $_ }
if ($rc -ne 0) { $script:Fail = 1 }

$suites = @{}
foreach ($l in $res) {
    if ($l -match '== (\w+) : (\d+) PASS, (\d+) FAIL, (\d+) WARN') {
        $suites[$Matches[1]] = @{ pass = [int]$Matches[2]; fail = [int]$Matches[3]; warn = [int]$Matches[4] }
    }
}
$resume = [ordered]@{
    systeme          = "Windows"
    versions         = $versions
    flow_s           = $flow
    prove_s          = $prove
    gnatprove_total  = $total
    harnais          = $suites
    resultat_global  = $(if ($res -contains "RESULTAT GLOBAL : PASS") { "PASS" } else { "FAIL" })
}
# UTF-8 sans BOM, lisible par compare.py
[IO.File]::WriteAllText((Join-Path $Out "resume.json"), ($resume | ConvertTo-Json -Depth 5))
Write-Host "Resume : traces\windows\resume.json  (comparer : python portage\compare.py)"
exit $script:Fail
