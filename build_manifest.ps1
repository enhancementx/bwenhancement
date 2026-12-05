$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$excluded = @(
    "init.lua",
    "manifest.json",
    "version.txt",
    "upload.bat",
    "build_manifest.ps1",
    "README.md",
    ".gitignore",
    "E",
    "Opi",
    "fa.webp"
)

$items = @(
    Get-ChildItem -LiteralPath $root -File -Recurse |
        Where-Object { $_.FullName -notmatch "[\\/]\.git[\\/]" } |
        ForEach-Object {
            $relative = $_.FullName.Substring($root.Length + 1).Replace("\", "/")
            if ($excluded -notcontains $relative) {
                [PSCustomObject]@{ Path = $relative; FullPath = $_.FullName; Size = $_.Length }
            }
        } |
        Sort-Object Path
)

$files = @($items | ForEach-Object { $_.Path })
$sizes = [ordered]@{}
$checksums = [ordered]@{}

foreach ($item in $items) {
    $sizes[$item.Path] = $item.Size

    # Adler-32 is intentionally simple so the Luau bootstrap can calculate
    # the same checksum without depending on executor-specific crypto APIs.
    [long]$a = 1
    [long]$b = 0
    $bytes = [System.IO.File]::ReadAllBytes($item.FullPath)
    foreach ($byte in $bytes) {
        $a = ($a + [long]$byte) % 65521
        $b = ($b + $a) % 65521
    }
    $checksums[$item.Path] = $b.ToString("x4") + $a.ToString("x4")
}

$manifest = [ordered]@{
    name = "Enhancement.gg"
    repository = "enhancementx/bwenhancement"
    files = $files
    sizes = $sizes
    checksums = $checksums
}

$json = ConvertTo-Json -InputObject $manifest -Depth 8
$utf8NoBom = New-Object System.Text.UTF8Encoding($false)
[System.IO.File]::WriteAllText((Join-Path $root "manifest.json"), $json + [Environment]::NewLine, $utf8NoBom)
