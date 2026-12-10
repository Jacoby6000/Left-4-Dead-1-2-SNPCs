param(
    [string]$GameDirectory='C:\Program Files (x86)\Steam\steamapps\common\GarrysMod',
    [ValidateRange(30000,180000)][int]$TimeoutMilliseconds=100000,
    [ValidateSet('baseline-v1','smoker-v1','charger-v1','jockey-v1','effects-v1')][string]$Scenario='baseline-v1'
)
$ErrorActionPreference='Stop'
if ((Get-Process -Id $PID).SessionId -eq 0) { throw 'Run the GMod fixture in the interactive Windows desktop session.' }
if (Get-Process gmod,hl2,srcds -ErrorAction SilentlyContinue) { throw 'Close the running game before testing.' }
$root=Split-Path $PSScriptRoot -Parent
$data=Join-Path $GameDirectory 'garrysmod\data'
foreach ($name in @('l4d_si_compat_runtime_request.txt','ose_smoke_request.txt','ose_multiplayer_request.txt','ose_l4d2_probe_request.txt','ose_survival_test_request.txt','ose_survival_host_request.json','ose_dependency_download_request.txt')) {
    if (Test-Path (Join-Path $data $name)) { throw "Pending test/setup request: $name" }
}
. (Join-Path $PSScriptRoot 'Dependency.ps1')
$lock=Get-Content -Raw (Join-Path $root 'dependency-lock.json') | ConvertFrom-Json
$dependency=Join-Path $root $lock.directory
$package=Join-Path $root "external\packages\$($lock.sha256).gma"
if (!(Test-CompatDependencyPackage $package $lock)) { throw 'Pinned dependency package differs. Run scripts/prepare-dependency.ps1 with the pinned archive.' }
if ((Get-CompatDependencyTreeHash $dependency) -cne $lock.tree_sha256) { throw 'Prepared VJ Base differs from the audited tree.' }
$links=@(@{Path=(Join-Path $GameDirectory 'garrysmod\addons\l4d_specials_compat');Target=$root},@{Path=(Join-Path $GameDirectory 'garrysmod\addons\vjbase_compat_pinned');Target=$dependency})
foreach ($link in $links) { if (Test-Path $link.Path) { throw "Existing addon link requires review: $($link.Path)" } }
Get-ChildItem (Join-Path $GameDirectory 'garrysmod\addons') | Where-Object Name -like 'ose_survival*' | ForEach-Object { throw 'A survival dependency lease is active.' }
$logs=Join-Path $root 'logs'
New-Item -ItemType Directory -Path $logs -Force | Out-Null
$request=Join-Path $data 'l4d_si_compat_runtime_request.txt'
$result=Join-Path $data 'l4d_si_compat_runtime_results.json'
if (Test-Path $result) { Remove-Item -LiteralPath $result }
$console=Join-Path $GameDirectory 'garrysmod\console.log'
$offset=if (Test-Path $console) { (Get-Item $console).Length } else { 0 }
$watcher=New-Object IO.FileSystemWatcher $data, (Split-Path $result -Leaf)
$watcher.EnableRaisingEvents=$true
$created=@()
$process=$null
try {
    foreach ($link in $links) { New-Item -ItemType Junction -Path $link.Path -Target $link.Target | Out-Null; $created += $link }
    [IO.File]::WriteAllText($request,$Scenario,[Text.Encoding]::ASCII)
    $arguments='-game garrysmod -console -condebug -noworkshop -insecure -windowed -w 800 -h 600 -novid -nosound -disableluarefresh +sv_lan 1 +maxplayers 1 +sv_cheats 1 +ai_disabled 1 +gamemode sandbox +map gm_construct'
    $process=Start-Process (Join-Path $GameDirectory 'bin\win64\gmod.exe') -WorkingDirectory $GameDirectory -ArgumentList $arguments -PassThru
    $change=$watcher.WaitForChanged(([IO.WatcherChangeTypes]::Created -bor [IO.WatcherChangeTypes]::Renamed),$TimeoutMilliseconds)
    if ($change.TimedOut) { throw 'No bounded runtime baseline report; inspect logs.' }
} finally {
    if ($process -and !$process.HasExited) { $process.Kill(); $process.WaitForExit() }
    if (Test-Path $request) { Remove-Item -LiteralPath $request }
    foreach ($link in $created) {
        $item=Get-Item -LiteralPath $link.Path
        if ($item.LinkType -ne 'Junction' -or $item.Target -notcontains $link.Target) { throw 'Addon link changed; cleanup refused.' }
        [IO.Directory]::Delete($link.Path)
    }
    $watcher.Dispose()
    if (Test-Path $console) {
        $bytes=[IO.File]::ReadAllBytes($console)
        if ($bytes.Length -lt $offset) { $offset=0 }
        $text=[Text.Encoding]::UTF8.GetString($bytes,$offset,$bytes.Length-$offset)
        Set-Content (Join-Path $logs 'runtime-console.log') $text
    }
    if (Test-Path $result) { Copy-Item -LiteralPath $result -Destination (Join-Path $logs 'runtime-results.json') }
}
$report=Get-Content -Raw $result | ConvertFrom-Json
$report.tests | Format-Table name,passed,error -Wrap
if (!$report.complete -or $report.scenario -ne $Scenario -or @($report.tests | Where-Object { !$_.passed }).Count) { throw 'Runtime fixture assertions failed.' }
if ($text -match '(?m)^\[(l4d_specials_compat|vjbase_compat_pinned)\]|Timer Failed!|Changing collision rules within a callback') { throw 'Unhandled addon errors or unsafe physics changes; inspect logs/runtime-console.log.' }
