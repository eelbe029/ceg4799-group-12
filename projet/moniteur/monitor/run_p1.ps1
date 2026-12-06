# Partie 1 (M1-M3), Windows : meme role que run_p1.sh (flow, prove, test),
# a lancer dans PowerShell. Les outils viennent d'Alire (crate d'outils
# contenant gnatprove 14.1.1, gnat_native 14.2.1, gprbuild).
# Remarques : (1) lance depuis Git Bash (msys), why3server ne demarre pas et
# aucun prouveur n'est appele, d'ou ce script PowerShell; (2) avec -j0,
# les prouveurs ne sont pas appeles sous Windows (0 % prouve) : -j1.
#
# Usage : .\run_p1.ps1 [flow|prove|test|all] [-Outils C:\chemin\crate_outils]
param(
  [string]$What = "all",
  [string]$Outils = "$HOME\spark\outils"
)
$ErrorActionPreference = "Continue"
$Here = $PSScriptRoot
$T = Join-Path $Here "..\traces"
New-Item -ItemType Directory -Force $T | Out-Null
Set-Location $Here
$Gpr = Join-Path $Here "monitor.gpr"

function Invoke-Alr([string[]]$CmdArgs) {
  Push-Location $Outils
  try { & alr -n exec -- @CmdArgs 2>&1 | ForEach-Object { "$_" } } finally { Pop-Location }
  $script:Code = $LASTEXITCODE
}

$Vers = (Invoke-Alr @("gnatprove", "--version") | Select-Object -Skip 1 -First 1)
$Gnat = (Invoke-Alr @("gnat", "--version") | Select-Object -First 1)

function Invoke-Step([string]$Trace, [string[]]$CmdArgs) {
  $f = Join-Path $T $Trace
  $lines = @("# $(Get-Date -Format s)  Windows  $Gnat / gnatprove: $Vers", "`$ $($CmdArgs -join ' ')")
  $lines += Invoke-Alr $CmdArgs
  $lines += "[code de sortie : $script:Code]"
  $lines | Tee-Object -FilePath $f
}

if ($What -in "flow", "all") {
  Invoke-Step "P1_flow_windows.txt" @("gnatprove", "-P", $Gpr, "--mode=flow", "--report=all", "-j1")
}
if ($What -in "prove", "all") {
  $start = Get-Date
  Invoke-Step "P1_prove_windows.txt" @("gnatprove", "-P", $Gpr, "--mode=prove", "--level=2", "--report=all", "-j1", "-f")
  $s = [int]((Get-Date) - $start).TotalSeconds
  "temps de preuve : $s s" | Tee-Object -FilePath (Join-Path $T "P1_prove_windows.txt") -Append
  Get-Content (Join-Path $Here "obj\gnatprove\gnatprove.out") |
    Select-String -Pattern '^(SPARK Analysis|Total|Run-time|Assertions|Functional|Data|Flow|Initialization|Termination)' |
    ForEach-Object { $_.Line } | Tee-Object -FilePath (Join-Path $T "P1_prove_resume_windows.txt")
}
if ($What -in "test", "all") {
  Invoke-Step "P1_build_windows.txt" @("gprbuild", "-P", $Gpr)
  $f = Join-Path $T "P1_test_monitor_windows.txt"
  $lines = @("# $(Get-Date -Format s)  Windows", "`$ bin\test_monitor.exe")
  $lines += (& (Join-Path $Here "bin\test_monitor.exe") 2>&1 | ForEach-Object { "$_" })
  $lines += "[code de sortie : $LASTEXITCODE]"
  $lines | Tee-Object -FilePath $f
}
