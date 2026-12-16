$ErrorActionPreference = 'Stop'
$fixture = Join-Path ([IO.Path]::GetTempPath()) ('autocraft package ' + [guid]::NewGuid())
$fixtureScripts = Join-Path $fixture 'scripts'
$package = Join-Path $fixtureScripts 'msvc\package-exe.bat'
$clean = Join-Path $fixtureScripts 'clean.bat'

try {
    [IO.Directory]::CreateDirectory((Join-Path $fixtureScripts 'msvc')) | Out-Null
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'clean.bat') -Destination $clean
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'msvc\package-exe.bat') -Destination $package
    $payload = 'release executable fixture'
    $cargo = @'
@echo off
if not exist "dist\autocraft\data\settings.db" exit /b 8
if not "%~9"=="target\package" exit /b 9
if not exist "%~9\x86_64-pc-windows-msvc\release\deps\" mkdir "%~9\x86_64-pc-windows-msvc\release\deps" || exit /b 1
> "%~9\x86_64-pc-windows-msvc\release\autocraft.exe" echo release executable fixture
> "%~9\x86_64-pc-windows-msvc\release\deps\intermediate.obj" echo intermediate
'@
    [IO.File]::WriteAllText((Join-Path $fixtureScripts 'msvc\cargo-msvc.bat'), $cargo.Replace("`r", '').Replace("`n", "`r`n"))
    $debug = Join-Path $fixture 'target\debug'
    $staging = Join-Path $fixture 'target\package'
    $data = Join-Path $fixture 'dist\autocraft\data\settings.db'
    [IO.Directory]::CreateDirectory($debug) | Out-Null
    [IO.Directory]::CreateDirectory((Split-Path $data)) | Out-Null
    [IO.File]::WriteAllText($data, 'keep data')

    & $package
    if ($LASTEXITCODE -ne 0 -or (Test-Path -LiteralPath $staging)) { throw 'Default packaging did not remove intermediates.' }
    if (!(Test-Path -LiteralPath $debug -PathType Container)) { throw 'Default cleanup removed the development cache.' }
    $exe = Join-Path $fixture 'dist\autocraft\autocraft.exe'
    $archive = Join-Path $fixture 'dist\autocraft-x64.zip'
    if ((Get-Content -LiteralPath $exe) -ne $payload) { throw 'Published EXE content differs.' }
    Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem
    $zip = [IO.Compression.ZipFile]::OpenRead($archive)
    try {
        if ($zip.Entries.Count -ne 1 -or $zip.Entries[0].FullName -ne 'autocraft/autocraft.exe') {
            throw 'The ZIP must contain only the release EXE.'
        }
    } finally {
        $zip.Dispose()
    }

    & $package -Clean none
    if ($LASTEXITCODE -ne 0 -or !(Test-Path -LiteralPath $staging)) { throw 'Packaging did not replace the ZIP and retain intermediates.' }

    & $clean none
    if ($LASTEXITCODE -ne 0 -or !(Test-Path -LiteralPath $staging)) { throw 'Cleanup did not honor none.' }

    & $package '../invalid'
    if ($LASTEXITCODE -ne 2) { throw 'Packaging accepted an unsafe version.' }
    & $package 0.1.0-rc.1+local full
    if ($LASTEXITCODE -ne 0 -or !(Test-Path -LiteralPath (Join-Path $fixture 'dist\autocraft-0.1.0-rc.1+local-x64.zip'))) {
        throw 'Packaging did not publish a versioned ZIP.'
    }
    if (Test-Path -LiteralPath (Join-Path $fixture 'target')) { throw 'Post-package full cleanup did not remove target.' }

    [IO.Directory]::CreateDirectory($debug) | Out-Null
    & $clean full
    if ($LASTEXITCODE -ne 0 -or (Test-Path -LiteralPath (Join-Path $fixture 'target'))) { throw 'Full cleanup did not remove target.' }
    if ((Get-Content -LiteralPath $data) -ne 'keep data' -or !(Test-Path -LiteralPath $archive)) {
        throw 'Cleanup changed release artifacts or runtime data.'
    }
    Write-Host 'Package and cleanup regression passed.'
} finally {
    if (Test-Path -LiteralPath $fixture) { Remove-Item -LiteralPath $fixture -Recurse -Force }
}
