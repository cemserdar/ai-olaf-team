# CI: Depodaki tüm .ps1 dosyalarını PowerShell ayrıştırıcısıyla sözdizimi açısından kontrol eder.
$ErrorActionPreference = 'Stop'
$root = Resolve-Path (Join-Path $PSScriptRoot '..\..')
$files = Get-ChildItem -Path $root -Recurse -Filter *.ps1 -File | Where-Object { $_.FullName -notmatch '[\\/]\.git[\\/]' }
$failed = 0
foreach ($f in $files) {
    $tokens = $null; $errors = $null
    [System.Management.Automation.Language.Parser]::ParseFile($f.FullName, [ref]$tokens, [ref]$errors) | Out-Null
    if ($errors -and $errors.Count -gt 0) {
        $failed++
        foreach ($e in $errors) {
            Write-Host "::error file=$($f.FullName),line=$($e.Extent.StartLineNumber)::$($e.Message)"
        }
    } else {
        Write-Host "ok  $($f.FullName.Substring($root.Path.Length + 1))"
    }
}
if ($failed -gt 0) { Write-Host "$failed dosyada sözdizimi hatası var"; exit 1 }
Write-Host "Tüm $($files.Count) PowerShell betiği ayrıştırıldı."
