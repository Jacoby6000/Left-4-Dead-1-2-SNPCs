function Test-CompatDependencyPackage {
    param([string]$Path, $Lock)
    $item = Get-Item -LiteralPath $Path -ErrorAction SilentlyContinue
    return $item -and !$item.PSIsContainer -and $item.Length -eq $Lock.size -and
        (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToLowerInvariant() -ceq $Lock.sha256
}

function Get-CompatDependencyTreeHash {
    param([Parameter(Mandatory=$true)][string]$Directory)
    $root = (Resolve-Path -LiteralPath $Directory).Path.TrimEnd('\')
    $entries = Get-ChildItem -LiteralPath $root -Recurse -Force
    if (@($entries | Where-Object { $_.Attributes -band [IO.FileAttributes]::ReparsePoint }).Count) { throw 'Dependency reparse points require review.' }
    $lines = [string[]]@($entries | Where-Object { !$_.PSIsContainer } | ForEach-Object {
        $relative = $_.FullName.Substring($root.Length + 1).Replace('\','/').ToLowerInvariant()
        "$relative`t$($_.Length)`t$((Get-FileHash -LiteralPath $_.FullName -Algorithm SHA256).Hash.ToLowerInvariant())"
    })
    [Array]::Sort($lines, [StringComparer]::Ordinal)
    $bytes = [Text.Encoding]::UTF8.GetBytes(($lines -join "`n") + "`n")
    $hasher = [Security.Cryptography.SHA256]::Create()
    try { return ([BitConverter]::ToString($hasher.ComputeHash($bytes))).Replace('-','').ToLowerInvariant() }
    finally { $hasher.Dispose() }
}
