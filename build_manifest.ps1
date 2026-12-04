$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$excluded = @(
    "init.lua",
    "manifest.json",
    "version.txt",
    "upload.bat",
    "build_manifest.ps1",
    "README.md",
    ".gitignore"
)

$items = @(
    Get-ChildItem -LiteralPath $root -File -Recurse |
        Where-Object { $_.FullName -notmatch "[\\/]\.git[\\/]" } |
        ForEach-Object {
            $relative = $_.FullName.Substring($root.Length + 1).Replace("\", "/")
            if ($excluded -notcontains $relative) { [PSCustomObject]@{ Path = $relative; Size = $_.Length } }
        } |
        Sort-Object Path
)

$files = @($items | ForEach-Object { $_.Path })
$sizes = [ordered]@{}
foreach ($item in $items) { $sizes[$item.Path] = $item.Size }

$manifest = [ordered]@{
    name = "Enhancement.gg"
    repository = "enhancementx/bwenhancement"
    files = $files
    sizes = $sizes
}
$json = ConvertTo-Json -InputObject $manifest -Depth 8
$utf8NoBom = New-Object System.Text.UTF8Encoding($false)
[System.IO.File]::WriteAllText((Join-Path $root "manifest.json"), $json + [Environment]::NewLine, $utf8NoBom)
