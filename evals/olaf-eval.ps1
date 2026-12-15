# AI OLAF TEAM - olaf-eval (Windows): olaf-eval.sh betiğini Git for Windows bash'i ile çalıştırır.
# Kullanım: .olaf\evals\olaf-eval.ps1 <list|start|score|report|history|clean> [seçenekler]
# Gerekenler: Git for Windows (bash), node
$ErrorActionPreference = 'Stop'
$script = Join-Path $PSScriptRoot 'olaf-eval.sh'
$bash = $null
$git = Get-Command git -ErrorAction SilentlyContinue
if ($git) {
    $root = Split-Path (Split-Path $git.Source -Parent) -Parent
    foreach ($c in @((Join-Path $root 'bin\bash.exe'), (Join-Path $root 'usr\bin\bash.exe'))) {
        if (Test-Path -LiteralPath $c) { $bash = $c; break }
    }
}
if (-not $bash) {
    $b = Get-Command bash -ErrorAction SilentlyContinue
    if ($b -and $b.Source -notmatch 'System32') { $bash = $b.Source }
}
if (-not $bash) { Write-Error 'bash bulunamadı. Git for Windows kurun: https://git-scm.com/download/win'; exit 2 }
& $bash $script @args
exit $LASTEXITCODE
