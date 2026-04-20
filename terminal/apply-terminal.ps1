# Windows Terminal settings.json patcher (theme-aware)
#
# - Merges themes/<slug>/scheme.json into schemes[] (dedupe by name)
# - Sets profiles.defaults.colorScheme / font / acrylic / backgroundImage from theme.json
# - Backs up settings.json to settings.json.bak.<YYYYMMDD-HHmm>
# - UTF-8 (no BOM) I/O throughout, to avoid mojibake on Korean/CJK profile names
#
# Run:
#   powershell -NoProfile -ExecutionPolicy Bypass -File terminal/apply-terminal.ps1 \
#       -ThemeDir "<abs path>" -ThemeSlug "<slug>"
#
# Environment fallback:
#   THEME_DIR, THEME_SLUG

[CmdletBinding()]
param(
  [string]$ThemeDir,
  [string]$ThemeSlug
)

$ErrorActionPreference = 'Stop'

# ---- Force UTF-8 I/O so Git Bash (UTF-8 stdout) doesn't mojibake our logs ----
# On Korean Windows (locale CP949), PowerShell 5.x emits console output in CP949
# by default. When piped through Git Bash (which expects UTF-8), any non-ASCII
# text — including Write-Warning's localized "경고:" prefix — is rendered as
# replacement characters. Force UTF-8 no-BOM end-to-end.
try {
  [Console]::OutputEncoding      = New-Object System.Text.UTF8Encoding($false)
  [Console]::InputEncoding       = New-Object System.Text.UTF8Encoding($false)
  $OutputEncoding                = New-Object System.Text.UTF8Encoding($false)
  $PSDefaultParameterValues['Out-File:Encoding'] = 'utf8'
} catch {
  # Non-fatal: very old PowerShell or restricted hosts may refuse. Continue.
}

# ---- UTF-8 fixed I/O helpers ------------------------------------------
# Windows PowerShell 5.x Get-Content reads with system ANSI codepage by default,
# which mojibake-s UTF-8 (no BOM) files on Korean Windows. Use .NET directly.
function Read-Utf8Text([string]$Path) {
  return [System.IO.File]::ReadAllText($Path, (New-Object System.Text.UTF8Encoding($false)))
}
function Write-Utf8NoBomText([string]$Path, [string]$Content) {
  [System.IO.File]::WriteAllText($Path, $Content, (New-Object System.Text.UTF8Encoding($false)))
}

# ---- resolve params ---------------------------------------------------
if (-not $ThemeDir)  { $ThemeDir  = $env:THEME_DIR }
if (-not $ThemeSlug) { $ThemeSlug = $env:THEME_SLUG }
if (-not $ThemeDir) {
  Write-Error "ThemeDir not provided (pass -ThemeDir or set THEME_DIR env)."
  exit 2
}
if (-not (Test-Path $ThemeDir)) {
  Write-Error "Theme directory not found: $ThemeDir"
  exit 1
}

$ThemeJsonPath  = Join-Path $ThemeDir 'theme.json'
$SchemePath     = Join-Path $ThemeDir 'scheme.json'
if (-not (Test-Path $ThemeJsonPath)) { Write-Error "theme.json not found: $ThemeJsonPath";  exit 1 }
if (-not (Test-Path $SchemePath))    { Write-Error "scheme.json not found: $SchemePath";    exit 1 }

$TerminalSettings = Join-Path $env:LOCALAPPDATA 'Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState\settings.json'
if (-not (Test-Path $TerminalSettings)) {
  Write-Error "Windows Terminal settings.json not found: $TerminalSettings"
  exit 1
}

# ---- load theme + scheme ----------------------------------------------
$theme  = (Read-Utf8Text $ThemeJsonPath) | ConvertFrom-Json
$scheme = (Read-Utf8Text $SchemePath)    | ConvertFrom-Json

# ---- background image discovery ---------------------------------------
$bgCandidates = @(Get-ChildItem -Path $ThemeDir -Filter 'background.*' -File -ErrorAction SilentlyContinue |
                  Where-Object { $_.Extension -match '^\.(jpg|jpeg|png|webp|gif|bmp|tiff?)$' })
$bgImageFs   = if ($bgCandidates.Count -gt 0) { $bgCandidates[0].FullName } else { $null }
$bgImagePath = if ($bgImageFs) { ($bgImageFs -replace '\\','/') } else { $null }
$hasBgImage  = [bool]$bgImageFs

# ---- backup ------------------------------------------------------------
$stamp  = Get-Date -Format 'yyyyMMdd-HHmm'
$backup = "$TerminalSettings.bak.$stamp"
Copy-Item -LiteralPath $TerminalSettings -Destination $backup -Force
Write-Host "backup: $backup"

# ---- read existing settings -------------------------------------------
$raw  = Read-Utf8Text $TerminalSettings
$json = $raw | ConvertFrom-Json

# ---- merge schemes (dedupe by name, append) ---------------------------
$existing = @()
if ($json.PSObject.Properties.Name -contains 'schemes' -and $null -ne $json.schemes) {
  $existing = @($json.schemes | Where-Object { $_.name -ne $scheme.name })
}
$newSchemes = @($existing + $scheme)
if ($json.PSObject.Properties.Name -contains 'schemes') {
  $json.schemes = $newSchemes
} else {
  $json | Add-Member -NotePropertyName schemes -NotePropertyValue $newSchemes
}

# ---- ensure profiles.defaults -----------------------------------------
if (-not ($json.PSObject.Properties.Name -contains 'profiles') -or $null -eq $json.profiles) {
  $json | Add-Member -NotePropertyName profiles -NotePropertyValue ([pscustomobject]@{})
}
if (-not ($json.profiles.PSObject.Properties.Name -contains 'defaults') -or $null -eq $json.profiles.defaults) {
  $json.profiles | Add-Member -NotePropertyName defaults -NotePropertyValue ([pscustomobject]@{}) -Force
}
$defaults = $json.profiles.defaults

# ---- helpers -----------------------------------------------------------
function Set-JsonProp($obj, [string]$name, $value) {
  if ($obj.PSObject.Properties.Name -contains $name) {
    $obj.$name = $value
  } else {
    $obj | Add-Member -NotePropertyName $name -NotePropertyValue $value -Force
  }
}
function Remove-JsonProp($obj, [string]$name) {
  if ($obj.PSObject.Properties.Name -contains $name) {
    $obj.PSObject.Properties.Remove($name) | Out-Null
  }
}

# ---- apply colorScheme + terminal block from theme.json ---------------
Set-JsonProp $defaults 'colorScheme' $scheme.name

# font
$fontFace = 'Cascadia Code'
$fontSize = 11
if ($theme.terminal -and $theme.terminal.font) {
  if ($theme.terminal.font.face) { $fontFace = $theme.terminal.font.face }
  if ($theme.terminal.font.size) { $fontSize = $theme.terminal.font.size }
}
Set-JsonProp $defaults 'font' ([pscustomobject]@{ face = $fontFace; size = $fontSize })

# acrylic
$useAcrylic = $false
if ($theme.terminal -and ($null -ne $theme.terminal.useAcrylic)) {
  $useAcrylic = [bool]$theme.terminal.useAcrylic
}
Set-JsonProp $defaults 'useAcrylic' $useAcrylic

# background image
if ($hasBgImage) {
  $opacity = 0.35
  $stretch = 'uniformToFill'
  $align   = 'center'
  if ($theme.terminal) {
    if ($null -ne $theme.terminal.backgroundImageOpacity)     { $opacity = [double]$theme.terminal.backgroundImageOpacity }
    if ($theme.terminal.backgroundImageStretchMode)           { $stretch = $theme.terminal.backgroundImageStretchMode }
    if ($theme.terminal.backgroundImageAlignment)             { $align   = $theme.terminal.backgroundImageAlignment }
  }
  Set-JsonProp $defaults 'backgroundImage'            $bgImagePath
  Set-JsonProp $defaults 'backgroundImageOpacity'     $opacity
  Set-JsonProp $defaults 'backgroundImageStretchMode' $stretch
  Set-JsonProp $defaults 'backgroundImageAlignment'   $align
  Write-Host "backgroundImage: $bgImagePath"
} else {
  Remove-JsonProp $defaults 'backgroundImage'
  Remove-JsonProp $defaults 'backgroundImageOpacity'
  Remove-JsonProp $defaults 'backgroundImageStretchMode'
  Remove-JsonProp $defaults 'backgroundImageAlignment'
  # Use Write-Host + explicit ASCII "WARN:" prefix instead of Write-Warning to
  # avoid the localized "경고:" prefix that renders as mojibake in Git Bash.
  Write-Host "WARN: no background image at $ThemeDir/background.<ext>. color scheme applied only." -ForegroundColor Yellow
}

# ---- write (UTF-8 no BOM) ---------------------------------------------
$outJson = $json | ConvertTo-Json -Depth 32
Write-Utf8NoBomText $TerminalSettings $outJson

Write-Host "applied: $TerminalSettings"
Write-Host "scheme : $($scheme.name)"
