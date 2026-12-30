# Runs the PowerShell commands of the guide, in Windows PowerShell 5.1 or PowerShell 7. The Crosslink program is never started.
$ErrorActionPreference = 'Continue'
$ProgressPreference = 'SilentlyContinue'
$C = "$env:GITHUB_WORKSPACE\check"; $B = "$C\blocks"; $T = "$env:RUNNER_TEMP\out"; $null = mkdir $T -Force
$exe = (Get-Process -Id $PID).Path
function Head($t) { ''; "=== $t" }
function Cmp($n, $flag) { $out | Set-Content "$T\out.txt" -Encoding UTF8; python "$C\compare.py" "$T\out.txt" "$C\expected\L$n.txt" $flag }
"PowerShell $($PSVersionTable.PSVersion) $($PSVersionTable.PSEdition), $((Get-CimInstance Win32_OperatingSystem).Caption) $([Environment]::OSVersion.Version)"

Head 'Step 1: a window as it opens, in the home folder, not in the download folder'
$D = "$HOME\Downloads"
"Downloads folder there: $(Test-Path $D)"; $null = mkdir $D -Force
$F = 'zebra-crosslink_v23_win32.exe'
curl.exe -sSL -o "$D\$F" "https://github.com/ShieldedLabs/crosslink_monolith/releases/download/v23/$F"
"size: $((Get-Item "$D\$F").Length)"
cd $HOME
'--- L74'; . $B\L74.ps1 2>&1 | Out-String -Width 300
'--- L86'; . $B\L86.ps1 2>&1 | Out-String -Width 300
Head 'cd "$HOME\Downloads", then the same'
cd "$HOME\Downloads"; "now in $PWD"
'--- L74'; $out = . $B\L74.ps1 2>&1 | Out-String -Width 300; $out
'--- L86, right digest'; $out = . $B\L86.ps1 2>&1 | Out-String; $out; Cmp 92
$good = '61882fc610d81357dab6318f4b361c3055b6578a4b626a84472e06d811b7f33c'
foreach ($v in @(('one digit wrong', ('7' + $good.Substring(1))), ('version 14 digest left in', '1d464e31ccc110e175d45e3edc0b7fb0b9583acc996e99f4398f390ec111297e'),
    ('copied with GitHub''s copy button', "sha256:$good"), ('capitals', $good.ToUpper()), ('space at the end', "$good "))) {
  $x = (Get-Content $B\L86.ps1 -Raw).Replace($good, $v[1])
  "--- L86, $($v[0]): $(. ([scriptblock]::Create($x)) 2>&1 | Out-String)".Trim()
}
"signature: $((Get-AuthenticodeSignature .\$F).Status)"

Head 'Settings file'
"LOCALAPPDATA = $env:LOCALAPPDATA; same as Windows' known folder: $($env:LOCALAPPDATA -eq [Environment]::GetFolderPath('LocalApplicationData')); exists: $(Test-Path $env:LOCALAPPDATA)"
"notepad found: $((Get-Command notepad).Source) (not opened: it needs a person)"
$p = "$env:LOCALAPPDATA\crosslink_s1_v2_zebrad.toml"; $p
"the %LOCALAPPDATA% form gives the same path: $((cmd /c 'echo %LOCALAPPDATA%\crosslink_s1_v2_zebrad.toml') -eq $p)"
python "$C\toml_check.py" $p

Head 'Password step before the app has run: no .cookie file'
"zebra folder there: $(Test-Path "$env:LOCALAPPDATA\zebra")"
'--- L188'; . $B\L188.ps1 2>&1 | Out-String -Width 300
$PSDefaultParameterValues.Clear()

Head 'Mock server on 127.0.0.1:8232, calls without a password'
$env:STAKE_WAIT = '250'
$mock = Start-Process python -ArgumentList "`"$C\mock.py`"", "`"$env:LOCALAPPDATA\zebra\.cookie`"", "`"$T\log.txt`"" -PassThru -WindowStyle Hidden
foreach ($i in 1..40) { if (Test-Path "$env:LOCALAPPDATA\zebra\.cookie") { break }; Start-Sleep -Milliseconds 500 }; Start-Sleep 1
'--- L198'; . $B\L198.ps1 2>&1 | Out-String -Width 300
Head 'Password step, then every call'
'--- L188 (prints nothing)'; . $B\L188.ps1 2>&1 | Out-String
'--- L198 getblockcount'; $out = . $B\L198.ps1 2>&1 | Out-String; $out; Cmp 202
'--- L261 requestfaucetdonation'; $out = . $B\L261.ps1 2>&1 | Out-String; $out; Cmp 265
'--- L261 again'; . $B\L261.ps1 2>&1 | Out-String
'--- L285 wallet_spendable_funds'; $out = . $B\L285.ps1 2>&1 | Out-String; $out; Cmp 291
'--- L357 wallet_staking_positions'; $out = . $B\L357.ps1 2>&1 | Out-String; $out; Cmp 363
$null = curl.exe -s http://127.0.0.1:8299/finality/before
'--- L401 get_tfl_recency_status, before finality'; $out = . $B\L401.ps1 2>&1 | Out-String; $out; Cmp 409
$null = curl.exe -s http://127.0.0.1:8299/finality/after
'--- L401 get_tfl_recency_status, after finality starts'; $out = . $B\L401.ps1 2>&1 | Out-String; $out; Cmp 429 --start
'--- staking_command (a name version 23 does not know)'
$x = (Get-Content $B\L198.ps1 -Raw).Replace('getblockcount', 'staking_command'); $out = . ([scriptblock]::Create($x)) 2>&1 | Out-String; $out; Cmp 480
Head 'Is the password sent to other addresses too?'
Invoke-RestMethod http://127.0.0.1:8299/elsewhere | ConvertTo-Json
Head 'New password (the app was restarted), old window'
$null = curl.exe -s http://127.0.0.1:8299/rotate
'--- L198'; . $B\L198.ps1 2>&1 | Out-String -Width 300
'--- L188, L198'; . $B\L188.ps1; $out = . $B\L198.ps1 2>&1 | Out-String; Cmp 202
Head 'A second, fresh window: the lines typed in one after the other'
((Get-Content $B\L188.ps1, $B\L198.ps1, $B\L285.ps1) -join "`n") + "`n" | & $exe -NoProfile -NoLogo -Command - 2>&1 | Out-String -Width 300

Head 'Mining variables: does a program started from this window get them?'
. $B\L222.ps1; $env:ZEBRA_MINING__INTERNAL_MINER_THREADS = "4"
cmd /c set ZEBRA_MINING
Head 'Processor counter (L241)'
'--- as printed, program not running'; . $B\L241.ps1 2>&1 | Out-String -Width 300
'--- same line for the mock server''s process'
$x = (Get-Content $B\L241.ps1 -Raw).Replace('zebra-crosslink_v23_win32', $mock.ProcessName); $x.Trim(); . ([scriptblock]::Create($x)) 2>&1 | Out-String

Head 'Stake call, answered after 250 seconds, no time limit given'
$x = (Get-Content $B\L198.ps1 -Raw).Replace('getblockcount', 'wallet_staking_action').Replace('"params":[]', '"params":[{"CreateNewDelegationBond":{"amount_zats":1000000,"target_finalizer":"zfinv1madeup"}}]')
$x.Trim(); $w = [Diagnostics.Stopwatch]::StartNew(); . ([scriptblock]::Create($x)) 2>&1 | Out-String -Width 300; "ended after $([int]$w.Elapsed.TotalSeconds) seconds"

Head 'What the server saw'
Get-Content "$T\log.txt"
$null = curl.exe -s http://127.0.0.1:8299/quit
Remove-Item "$D\$F"
exit 0
