#!/usr/bin/env pwsh
<#
.SYNOPSIS
  Build the Claude Code one-click installer pack for Chinese Windows users.
.DESCRIPTION
  1. Installs claude-code JS package (--ignore-scripts, no binary download)
  2. Downloads win32-x64 native binary from npmmirror
  3. Pre-packages everything to _internal/preinstalled/
  4. Ensures all .bat files are GBK (ANSI) + CRLF for correct Chinese display in console
  5. 首次安装.bat becomes pure xcopy — zero network dependency
#>
param(
    [string]$Version = ''
)

$ErrorActionPreference = 'Stop'
$Root = Split-Path -Parent $MyInvocation.MyCommand.Path
$NodeDir = Join-Path $Root '_internal\node'
$PreinstalledDir = Join-Path $Root '_internal\preinstalled'
$PkgName = '@anthropic-ai/claude-code'
$NativePkg = '@anthropic-ai/claude-code-win32-x64'
$Registry = 'https://registry.npmmirror.com'

# ---- helpers ----
function Get-InstalledVersion {
    $pkgJson = Join-Path $NodeDir 'node_modules\@anthropic-ai\claude-code\package.json'
    if (-not (Test-Path $pkgJson)) {
        Write-Error 'claude-code not installed. Run: cd _internal\node && .\npm.cmd install -g @anthropic-ai/claude-code --ignore-scripts --no-optional'
        exit 1
    }
    return (Get-Content $pkgJson -Raw -Encoding UTF8 | ConvertFrom-Json).version
}

function Convert-EnsureGBK {
    param([string]$FilePath)

    $bytes = [System.IO.File]::ReadAllBytes($FilePath)
    $needsRewrite = $false

    # Detect encoding and read content
    if ($bytes.Length -gt 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF) {
        Write-Host "  Converting from UTF-8 BOM to GBK: $(Split-Path $FilePath -Leaf)"
        $content = [System.Text.Encoding]::UTF8.GetString($bytes)
        $needsRewrite = $true
    } else {
        $content = [System.Text.Encoding]::GetEncoding(936).GetString($bytes)
        if ($content.Contains([char]0xFFFD)) {
            Write-Host "  Repairing (UTF-8 bytes in ANSI file): $(Split-Path $FilePath -Leaf)"
            $content = [System.Text.Encoding]::UTF8.GetString($bytes)
            $needsRewrite = $true
        } else {
            Write-Host "  GBK OK: $(Split-Path $FilePath -Leaf)"
        }
    }

    # Remove chcp 65001 (causes console rendering issues)
    if ($content -match 'chcp 65001') {
        $content = $content -replace "chcp 65001 >nul\s*\r?\n?", ''
        Write-Host "    Removed chcp 65001"
        $needsRewrite = $true
    }

    # Always ensure CRLF line endings (cmd.exe requirement)
    if ($content -match "(?<!\r)\n") {
        $content = $content -replace "(?<!\r)\n", "`r`n"
        $needsRewrite = $true
    }

    if ($needsRewrite) {
        $gbk = [System.Text.Encoding]::GetEncoding(936)
        [System.IO.File]::WriteAllText($FilePath, $content.TrimEnd() + "`r`n", $gbk)
    }
}

# ---- main ----
Push-Location $Root

# 1. Detect version
if (-not $Version) {
    $Version = Get-InstalledVersion
}
Write-Host "=== Target version: $Version ==="

# 2. Ensure JS package is installed (with shims)
Write-Host "`n[1] Ensuring JS package is installed..."
$env:PATH = "$NodeDir;$env:PATH"
Push-Location $NodeDir
$installed = Test-Path "node_modules\$PkgName\package.json"
if (-not $installed) {
    & .\npm.cmd config set registry $Registry
    & .\npm.cmd install -g $PkgName --ignore-scripts --no-optional --loglevel=warn
    if ($LASTEXITCODE -ne 0) {
        Write-Error 'npm install failed'
        Pop-Location; Pop-Location; exit 1
    }
    Write-Host '  JS package installed'
} else {
    Write-Host "  Already installed (v$Version)"
}
Pop-Location

# 3. Download native binary from npmmirror
Write-Host "`n[2] Downloading native binary..."
$PkgShort = ($NativePkg -split '/')[-1]
$TgzName = "$PkgShort-$Version.tgz"
$TgzPath = Join-Path $env:TEMP $TgzName
$ExtractDir = Join-Path $env:TEMP 'cc-extract'

$DownloadUrl = "$Registry/$NativePkg/-/$TgzName"
Write-Host "  URL: $DownloadUrl"
try {
    Invoke-WebRequest -Uri $DownloadUrl -OutFile $TgzPath -ErrorAction Stop
} catch {
    Write-Error "Download failed: $_"
    Write-Host "  Trying npm pack fallback..."
    Push-Location $env:TEMP
    & "$NodeDir\npm.cmd" config set registry $Registry
    & "$NodeDir\npm.cmd" pack "$NativePkg@$Version"
    $downloaded = Get-ChildItem "$env:TEMP\$PkgShort-*.tgz" | Sort-Object LastWriteTime -Descending | Select-Object -First 1
    if (-not $downloaded) { Write-Error 'npm pack also failed'; Pop-Location; Pop-Location; exit 1 }
    $TgzPath = $downloaded.FullName
    Pop-Location
}
Write-Host "  Downloaded: $([math]::Round((Get-Item $TgzPath).Length / 1MB, 1)) MB"

# 4. Extract and place binary
Write-Host "`n[3] Extracting and placing binary..."
if (Test-Path $ExtractDir) { Remove-Item -Recurse -Force $ExtractDir }
New-Item -ItemType Directory -Path $ExtractDir -Force | Out-Null
tar -xzf $TgzPath -C $ExtractDir

$ExtractedExe = Join-Path $ExtractDir 'package\claude.exe'
if (-not (Test-Path $ExtractedExe)) {
    $ExtractedExe = Join-Path $ExtractDir 'claude.exe'
}
if (-not (Test-Path $ExtractedExe)) {
    Write-Error "claude.exe not found in package"
    Get-ChildItem $ExtractDir -Recurse | Select-Object FullName
    exit 1
}

$BinDir = Join-Path $NodeDir "node_modules\$PkgName\bin"
if (-not (Test-Path $BinDir)) { New-Item -ItemType Directory -Path $BinDir -Force | Out-Null }
Copy-Item $ExtractedExe (Join-Path $BinDir 'claude.exe') -Force
Write-Host "  Binary placed: $([math]::Round((Get-Item $ExtractedExe).Length / 1MB, 1)) MB"

# 5. Pre-package everything to _internal/preinstalled/
Write-Host "`n[4] Pre-packaging to _internal/preinstalled/..."
if (Test-Path $PreinstalledDir) { Remove-Item -Recurse -Force $PreinstalledDir }
New-Item -ItemType Directory -Path $PreinstalledDir -Force | Out-Null

# Copy cmd shims
$shims = @('claude.cmd', 'claude.ps1', 'claude')
foreach ($s in $shims) {
    $src = Join-Path $NodeDir $s
    if (Test-Path $src) {
        Copy-Item $src (Join-Path $PreinstalledDir $s)
        Write-Host "  Copied: $s"
    }
}

# Copy node_modules/@anthropic-ai/claude-code/ (with binary in bin/)
# Strip nested native package first — binary is already in bin/
$ccSrc = Join-Path $NodeDir "node_modules\$PkgName"
$ccNestedNative = Join-Path $ccSrc "node_modules\$NativePkg"
if (Test-Path $ccNestedNative) {
    Remove-Item -Recurse -Force $ccNestedNative
    Write-Host "  Stripped duplicate: node_modules/$PkgName/node_modules/$NativePkg"
}
$ccDest = Join-Path $PreinstalledDir "node_modules\$PkgName"
$ccDestParent = Split-Path $ccDest -Parent
if (-not (Test-Path $ccDestParent)) { New-Item -ItemType Directory -Path $ccDestParent -Force | Out-Null }
Copy-Item $ccSrc $ccDest -Recurse -Force
Write-Host "  Copied: node_modules/$PkgName/"

# 6. Write version.txt
$Version | Out-File -FilePath (Join-Path $PreinstalledDir 'version.txt') -Encoding UTF8
Write-Host "  version.txt: $Version"

# 6. Convert .bat files to GBK (ANSI) for correct Chinese display in console
Write-Host "`n[6] Ensuring .bat files are GBK (ANSI)..."
Get-ChildItem -Path $Root -Filter '*.bat' -File | ForEach-Object {
    Convert-EnsureGBK -FilePath $_.FullName
}

# 7. Inject cross-file integrity hashes
Write-Host "`n[7] Injecting cross-file integrity hashes..."

$batPath = Join-Path $Root '首次安装.bat'
$htmlPath = Join-Path $Root '使用说明.html'

# Read HTML (UTF-8), strip its own marker, compute hash
$htmlText = Get-Content -Raw -Path $htmlPath -Encoding UTF8
$cleanHtmlText = $htmlText -replace '(?m)^\x3C!-- INTEGRITY_HASH_BAT=[A-Za-z0-9_]+ --\x3E\s*\r?\n?', ''
$cleanHtmlBytes = [System.Text.Encoding]::UTF8.GetBytes($cleanHtmlText)
$htmlHash = (Get-FileHash -InputStream ([System.IO.MemoryStream]::new($cleanHtmlBytes)) -Algorithm SHA256).Hash.ToLower()
Write-Host "  HTML content hash: $htmlHash"

# Generate base64-encoded PowerShell integrity script (UTF-16LE for -EncodedCommand)
$psScript = @"
`$html=Get-Content -Raw -Encoding UTF8 '.\使用说明.html'
`$clean=`$html -replace '(?m)^\x3C!-- INTEGRITY_HASH_BAT=[A-Fa-f0-9]{64} --\x3E\s*\r?\n?',''
`$cleanBytes=[System.Text.Encoding]::UTF8.GetBytes(`$clean)
`$ms=[System.IO.MemoryStream]::new(`$cleanBytes)
`$actual=(Get-FileHash -InputStream `$ms -Algorithm SHA256).Hash.ToLower()
`$ms.Dispose()
`$expected='$htmlHash'
if(`$actual -eq `$expected){Write-Host '  [OK] 完整性校验通过' -ForegroundColor Green;exit 0}else{Write-Host '  [!] 完整性校验失败! 使用说明.html 已被篡改，请重新下载部署包' -ForegroundColor Red;exit 1}
"@
$psBytes = [System.Text.Encoding]::Unicode.GetBytes($psScript)
$psBase64 = [Convert]::ToBase64String($psBytes)
Write-Host "  Base64 command length: $($psBase64.Length) chars"

# Read BAT (GBK/ANSI), inject hash marker and base64
$batText = Get-Content -Raw -Path $batPath -Encoding Default
$batText = $batText -replace ':: INTEGRITY_HASH_HTML=.*', ":: INTEGRITY_HASH_HTML=$htmlHash"
$batText = $batText -replace '__BASE64_PLACEHOLDER__', $psBase64
# Ensure CRLF (Get-Content strips CR)
$batText = $batText -replace "(?<!\r)\n", "`r`n"
$gbkEnc = [System.Text.Encoding]::GetEncoding(936)
[System.IO.File]::WriteAllText($batPath, $batText.TrimEnd() + "`r`n", $gbkEnc)
Write-Host "  BAT: htmlHash + base64 injected"

# Compute complete BAT hash (after injection)
$batBytes = [System.IO.File]::ReadAllBytes($batPath)
$batHash = (Get-FileHash -InputStream ([System.IO.MemoryStream]::new($batBytes)) -Algorithm SHA256).Hash.ToLower()
Write-Host "  BAT complete hash: $batHash"

# Inject batHash into HTML (marker comment only)
$htmlText = $htmlText -replace '(?m)^\x3C!-- INTEGRITY_HASH_BAT=.* --\x3E', "<!-- INTEGRITY_HASH_BAT=$batHash -->"
[System.IO.File]::WriteAllText($htmlPath, $htmlText.TrimEnd() + "`r`n", [System.Text.UTF8Encoding]::new($false))
Write-Host "  HTML: batHash injected"

# Post-injection verification
$vBat = Get-Content -Raw -Path $batPath -Encoding Default
if ($vBat -notmatch ':: INTEGRITY_HASH_HTML=[a-f0-9]{64}') {
    Write-Warning '  WARNING: BAT integrity marker malformed!'
}
if ($vBat -notmatch '-EncodedCommand [A-Za-z0-9+/=]{100,}') {
    Write-Warning '  WARNING: BAT base64 missing or malformed!'
}
$vHtml = Get-Content -Raw -Path $htmlPath -Encoding UTF8
if ($vHtml -notmatch '<!-- INTEGRITY_HASH_BAT=[a-f0-9]{64} -->') {
    Write-Warning '  WARNING: HTML integrity marker malformed!'
}
Write-Host '  Integrity injection complete.'

# 8. Cleanup
Remove-Item $TgzPath -Force -ErrorAction SilentlyContinue
Remove-Item $ExtractDir -Recurse -Force -ErrorAction SilentlyContinue

# Clean source node_modules from node dir (now in preinstalled)
$srcModules = Join-Path $NodeDir 'node_modules\@anthropic-ai'
if (Test-Path $srcModules) {
    Remove-Item -Recurse -Force $srcModules
    Write-Host "  Cleaned source: node_modules/@anthropic-ai/"
}
# Also remove shims from node dir (now in preinstalled)
@('claude.cmd', 'claude.ps1', 'claude') | ForEach-Object {
    $s = Join-Path $NodeDir $_
    if (Test-Path $s) { Remove-Item $s -Force }
}
Write-Host "  Cleaned shims from node dir"

# Remove old assets dir (replaced by preinstalled)
$oldAssets = Join-Path $Root '_internal\claude-code-assets'
if (Test-Path $oldAssets) {
    Remove-Item -Recurse -Force $oldAssets
    Write-Host "  Removed old: _internal/claude-code-assets/"
}

Write-Host "`n=== Build complete ==="
Write-Host "Preinstalled: $PreinstalledDir"
$totalMB = [math]::Round(((Get-ChildItem $PreinstalledDir -Recurse | Measure-Object Length -Sum).Sum / 1MB), 1)
Write-Host "Total size: $totalMB MB"
Pop-Location
