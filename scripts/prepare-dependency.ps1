param(
    [string]$WorkshopArchive = 'C:\Program Files (x86)\Steam\steamapps\workshop\content\4000\131759821\gmpublisher.gma',
    [string]$GameDirectory = 'C:\Program Files (x86)\Steam\steamapps\common\GarrysMod'
)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
. (Join-Path $PSScriptRoot 'Dependency.ps1')
$lock = Get-Content -Raw (Join-Path $root 'dependency-lock.json') | ConvertFrom-Json
$extractor = Join-Path $GameDirectory 'bin\win64\gmad.exe'
$packages = Join-Path $root 'external\packages'
$package = Join-Path $packages "$($lock.sha256).gma"
$dependency = Join-Path $root $lock.directory

if (Test-Path -LiteralPath $dependency) {
    if ((Get-CompatDependencyTreeHash $dependency) -cne $lock.tree_sha256) { throw "Prepared directory differs from the pinned tree: $dependency" }
}
if (Test-Path -LiteralPath $package) {
    if (!(Test-CompatDependencyPackage $package $lock)) { throw "Cached archive differs from the pinned package: $package" }
} elseif (!(Test-CompatDependencyPackage $WorkshopArchive $lock)) {
    throw "Supply the exact VJ Base $($lock.version) Workshop $($lock.id) archive ($($lock.sha256))."
}
if ((Test-Path -LiteralPath $dependency) -and (Test-Path -LiteralPath $package)) {
    Write-Output "VJ Base $($lock.version) archive and prepared tree already match."
    return
}

New-Item -ItemType Directory -Path $packages -Force | Out-Null
$scratch = Join-Path $packages ([guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $scratch | Out-Null
try {
    $source = $package
    if (!(Test-Path -LiteralPath $package)) {
        $source = Join-Path $scratch 'vjbase.gma'
        Copy-Item -LiteralPath $WorkshopArchive -Destination $source
        if (!(Test-CompatDependencyPackage $source $lock)) { throw 'Archive changed while being copied.' }
    }
    if (!(Test-Path -LiteralPath $dependency)) {
        $extracted = Join-Path $scratch 'extracted'
        & $extractor extract -file $source -out $extracted
        if ($LASTEXITCODE -ne 0) { throw 'VJ Base extraction failed.' }
        if ((Get-CompatDependencyTreeHash $extracted) -cne $lock.tree_sha256) { throw 'Extracted files differ from the pinned tree.' }
        [IO.Directory]::Move($extracted, $dependency)
    }
    if ($source -ne $package) { [IO.File]::Move($source, $package) }
} finally {
    Remove-Item -LiteralPath $scratch -Recurse -Force
}
Write-Output "VJ Base $($lock.version) prepared and verified: $dependency"
