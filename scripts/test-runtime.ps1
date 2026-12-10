param(
    [string]$GameDirectory='C:\Program Files (x86)\Steam\steamapps\common\GarrysMod',
    [ValidateRange(30000,180000)][int]$TimeoutMilliseconds=100000,
    [ValidateSet('baseline-v1','smoker-v1','charger-v1','jockey-v1','effects-v1','navigation-v1','spitter-v1','pursuit-v1')][string]$Scenario='baseline-v1',
    [ValidateSet('c5m2_park','c1m4_atrium','c2m5_concert')][string]$NavigationMap='c5m2_park'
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
$map='gm_construct'
$aiArguments='+ai_disabled 1'
$originalMount=$null
$temporaryMount=$null
if ($Scenario -in @('navigation-v1','pursuit-v1')) {
    $map=$NavigationMap
    $ignorePlayers=if ($Scenario -eq 'navigation-v1') { 1 } else { 0 }
    $aiArguments="+ai_disabled 0 +ai_ignoreplayers $ignorePlayers"
    $installedMap=Join-Path (Split-Path $GameDirectory -Parent) "Left 4 Dead 2\left4dead2\maps\$map.bsp"
    if (!(Test-Path -LiteralPath $installedMap)) { throw "The navigation probe requires the installed L4D2 map $map." }
    $mount=Join-Path $GameDirectory 'garrysmod\cfg\mountdepots.txt'
    $originalMount=[IO.File]::ReadAllBytes($mount)
    $mountText=[Text.Encoding]::UTF8.GetString($originalMount)
    $entry='(?im)^(\s*"left4dead2"\s+)"[01]"'
    $matchesFound=[regex]::Matches($mountText,$entry)
    if ($matchesFound.Count -eq 1) {
        $replacement=[regex]::Replace($mountText,$entry,'${1}"1"')
    } elseif ($matchesFound.Count -eq 0 -and $mountText -match '\}\s*$') {
        $replacement=[regex]::Replace($mountText,'\}\s*$',"`t`"left4dead2`"`t`"1`"`r`n}`r`n")
    } else { throw 'Mount configuration needs review before the navigation probe.' }
    $temporaryMount=[Text.Encoding]::UTF8.GetBytes($replacement)
    $mountBackup=Join-Path $logs ("mountdepots-original-"+[guid]::NewGuid().ToString('N')+'.bin')
    [IO.File]::WriteAllBytes($mountBackup,$originalMount)
}
$request=Join-Path $data 'l4d_si_compat_runtime_request.txt'
$result=Join-Path $data 'l4d_si_compat_runtime_results.json'
if (Test-Path $result) { Remove-Item -LiteralPath $result }
$console=Join-Path $GameDirectory 'garrysmod\console.log'
$offset=if (Test-Path $console) { (Get-Item $console).Length } else { 0 }
$watcher=New-Object IO.FileSystemWatcher $data, (Split-Path $result -Leaf)
$watcher.EnableRaisingEvents=$true
$created=@()
$process=$null
$mountWritten=$false
try {
    foreach ($link in $links) { New-Item -ItemType Junction -Path $link.Path -Target $link.Target | Out-Null; $created += $link }
    if ($temporaryMount) {
        if ([Convert]::ToBase64String([IO.File]::ReadAllBytes($mount)) -cne [Convert]::ToBase64String($originalMount)) { throw 'Mount configuration changed before the navigation probe.' }
        [IO.File]::WriteAllBytes($mount,$temporaryMount)
        $mountWritten=$true
    }
    [IO.File]::WriteAllText($request,$Scenario,[Text.Encoding]::ASCII)
    $arguments="-game garrysmod -console -condebug -noworkshop -insecure -windowed -w 800 -h 600 -novid -nosound -disableluarefresh +sv_lan 1 +maxplayers 1 +sv_cheats 1 $aiArguments +gamemode sandbox +map $map"
    $process=Start-Process (Join-Path $GameDirectory 'bin\win64\gmod.exe') -WorkingDirectory $GameDirectory -ArgumentList $arguments -PassThru
    $change=$watcher.WaitForChanged(([IO.WatcherChangeTypes]::Created -bor [IO.WatcherChangeTypes]::Renamed),$TimeoutMilliseconds)
    if ($change.TimedOut) { throw 'No bounded runtime baseline report; inspect logs.' }
} finally {
    if ($process -and !$process.HasExited) { $process.Kill(); $process.WaitForExit() }
    if ($mountWritten) {
        try {
            if ([Convert]::ToBase64String([IO.File]::ReadAllBytes($mount)) -ceq [Convert]::ToBase64String($temporaryMount)) {
                [IO.File]::WriteAllBytes($mount,$originalMount)
            } else { Write-Warning "Mount configuration changed concurrently; original bytes are in $mountBackup" }
        } catch {
            Write-Warning "Mount configuration could not be restored; original bytes are in $mountBackup. $_"
        }
    }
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
if (!$report.complete -or $report.scenario -ne $Scenario -or $report.map -ne $map -or @($report.tests | Where-Object { !$_.passed }).Count) { throw 'Runtime fixture assertions failed.' }
if ($text -match '(?m)^\[(l4d_specials_compat|vjbase_compat_pinned)\]|Timer Failed!|Changing collision rules within a callback') { throw 'Unhandled addon errors or unsafe physics changes; inspect logs/runtime-console.log.' }
