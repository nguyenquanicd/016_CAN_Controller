# Runs every retained system testcase one after another and removes the Verilator build intermediates of each run
# directory afterwards (logs, receipts and the executable stay). Usage: powershell -File run_all_system_clean.ps1 [test ...]
param([string[]]$Tests)
$ip = Resolve-Path (Join-Path $PSScriptRoot '..\..')
$sim = Join-Path $ip 'verification\sim'
if (-not $Tests) { $Tests = Get-ChildItem (Join-Path $ip 'verification\tests\system') -Filter 'tb_sys_*.sv' | ForEach-Object { $_.BaseName } | Sort-Object }
foreach ($t in $Tests) {
  Write-Output "START $t"
  $out = & python (Join-Path $ip 'verification\env\run_system.py') $t 2>&1 | Out-String
  $line = ($out -split "`n" | Where-Object { $_ -match 'RESULT' } | Select-Object -Last 1)
  Write-Output "$t $line"
  $d = Get-ChildItem $sim -Directory -Filter "${t}_*" | Sort-Object LastWriteTime | Select-Object -Last 1
  if ($d) { Get-ChildItem $d.FullName -Recurse -File | Where-Object { $_.Extension -in '.o','.a','.gch','.d','.cpp','.h','.mk' } | Remove-Item -Force -ErrorAction SilentlyContinue }
}
Write-Output 'ALLDONE'
