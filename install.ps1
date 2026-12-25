# alex-theme-for-t3code Windows installer (PowerShell)
# Usage:
#   .\install.ps1                     install or update for current T3 Code version
#   .\install.ps1 -Force              rebuild even if already up to date
#   .\install.ps1 -KeepSrc            keep %USERPROFILE%\.alex-theme-for-t3code\src after build (for debugging)
#   .\install.ps1 -AutoUpdate         register Windows Scheduled Task (logon + every 6h, silent)
#   .\install.ps1 -RemoveAutoUpdate   remove the Scheduled Task
#   .\install.ps1 -ApplySettings      copy portable settings from config\ into %USERPROFILE%\.t3\userdata
#   .\install.ps1 -SaveSettings       snapshot %USERPROFILE%\.t3\userdata settings into config\

param(
  [switch]$Force,
  [switch]$KeepSrc,
  [switch]$AutoUpdate,
  [switch]$RemoveAutoUpdate,
  [switch]$ApplySettings,
  [switch]$SaveSettings
)

$ErrorActionPreference = "Stop"

$RepoDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$Work = if ($env:ALEX_THEME_HOME) { $env:ALEX_THEME_HOME } else { Join-Path $env:USERPROFILE ".alex-theme-for-t3code" }
$Src = Join-Path $Work "src"
$Front = Join-Path $Work "frontend"
$Web = Join-Path $Src "apps\web"
$Upstream = if ($env:ALEX_THEME_UPSTREAM) { $env:ALEX_THEME_UPSTREAM } else { "https://github.com/pingdotgg/t3code.git" }
$Patch = Join-Path $RepoDir "patches\alex-theme.patch"
$I18nKeys = Join-Path $RepoDir "patches\alex-theme-i18n.json"
$T3State = Join-Path $env:USERPROFILE ".t3\userdata"
$ConfigDir = Join-Path $RepoDir "config"
$SettingsFiles = @("client-settings.json", "settings.json", "keybindings.json")
$TaskName = "AlexThemeForT3CodeUpdate"

function Write-Log($msg) {
  Write-Host ("{0} {1}" -f (Get-Date -Format "yyyy-MM-dd HH:mm:ss"), $msg)
}

function Apply-AgentRules {
  $rulesSrc = Join-Path $ConfigDir "global-agent-rules.md"
  if (-not (Test-Path $rulesSrc)) { return }
  $targets = @(
    (Join-Path $env:USERPROFILE ".codex\AGENTS.md"),
    (Join-Path $env:USERPROFILE ".claude\CLAUDE.md"),
    (Join-Path $env:USERPROFILE ".gemini\GEMINI.md")
  )
  foreach ($target in $targets) {
    $parent = Split-Path -Parent $target
    New-Item -ItemType Directory -Force -Path $parent | Out-Null
    Copy-Item -Force $rulesSrc $target
  }
  $agyRoot = Join-Path $T3State "providers\antigravity"
  if (Test-Path $agyRoot) {
    Get-ChildItem -Path $agyRoot -Directory | ForEach-Object {
      Copy-Item -Force $rulesSrc (Join-Path $_.FullName "GEMINI.md")
    }
  }
  $codexCfg = Join-Path $env:USERPROFILE ".codex\config.toml"
  New-Item -ItemType Directory -Force -Path (Split-Path -Parent $codexCfg) | Out-Null
  $codexText = if (Test-Path $codexCfg) { Get-Content -Path $codexCfg -Raw } else { "" }
  $limitLine = "model_auto_compact_token_limit = 200000"
  if ($codexText -match "(?m)^\s*model_auto_compact_token_limit\s*=") {
    $codexText = [regex]::Replace($codexText, "(?m)^\s*model_auto_compact_token_limit\s*=.*$", $limitLine, 1)
  } elseif ($codexText -match "(?m)^\[") {
    $idx = ([regex]::Match($codexText, "(?m)^\[")).Index
    $codexText = $codexText.Insert($idx, "$limitLine`r`n`r`n")
  } else {
    $codexText = ($codexText.TrimEnd() + $(if ($codexText.Trim()) { "`r`n" } else { "" }) + "$limitLine`r`n")
  }
  Set-Content -Path $codexCfg -Value $codexText -NoNewline -Encoding UTF8
  Write-Log "Applied global agent token-efficiency rules (Codex, Claude, Antigravity)"
}

function Apply-PortableSettings {
  if (-not (Test-Path $ConfigDir)) { throw "No config folder found in $RepoDir." }
  New-Item -ItemType Directory -Force -Path $T3State | Out-Null
  foreach ($file in $SettingsFiles) {
    $srcFile = Join-Path $ConfigDir $file
    if (Test-Path $srcFile) { Copy-Item -Force $srcFile (Join-Path $T3State $file) }
  }
  Apply-AgentRules
  Write-Log "Applied portable T3 Code settings from $ConfigDir"
}

function Save-PortableSettings {
  New-Item -ItemType Directory -Force -Path $ConfigDir | Out-Null
  foreach ($file in $SettingsFiles) {
    $srcFile = Join-Path $T3State $file
    if (Test-Path $srcFile) { Copy-Item -Force $srcFile (Join-Path $ConfigDir $file) }
  }
  Write-Log "Saved portable T3 Code settings into $ConfigDir"
}

function Write-ThemeMeta {
  if (-not (Test-Path $Front)) { return }
  $localSha = ""
  $remoteSha = ""
  $hasUpdate = $false
  if (Test-Path (Join-Path $RepoDir ".git")) {
    try { $localSha = (git -C $RepoDir rev-parse --short HEAD 2>$null).Trim() } catch {}
    try {
      git -C $RepoDir remote get-url origin *> $null
      if ($LASTEXITCODE -eq 0) {
        git -C $RepoDir fetch -q origin main *> $null
        $remoteSha = (git -C $RepoDir rev-parse --short origin/main 2>$null).Trim()
        $localFull = (git -C $RepoDir rev-parse HEAD 2>$null).Trim()
        $remoteFull = (git -C $RepoDir rev-parse origin/main 2>$null).Trim()
        if ($localFull -and $remoteFull -and ($localFull -ne $remoteFull)) {
          $behind = [int]((git -C $RepoDir rev-list --count "HEAD..origin/main" 2>$null).Trim())
          if ($behind -gt 0) { $hasUpdate = $true }
        }
      }
    } catch {}
  }
  $updateCmd = "Set-Location `"$RepoDir`"; git pull; if (`$LASTEXITCODE -eq 0) { .\install.ps1 -Force -ApplySettings -AutoUpdate }"
  $meta = [ordered]@{
    localCommit = $localSha
    remoteCommit = $remoteSha
    hasRemoteUpdate = $hasUpdate
    checkedAt = (Get-Date).ToUniversalTime().ToString("yyyy-MM-ddTHH:mm:ssZ")
    platform = "win32"
    updateCommand = $updateCmd
  } | ConvertTo-Json -Compress
  [System.IO.File]::WriteAllText((Join-Path $Front "alex-theme-meta.json"), $meta, [System.Text.UTF8Encoding]::new($false))
}

function Register-AutoUpdateTask {
  $scriptPath = Join-Path $RepoDir "install.ps1"
  $action = New-ScheduledTaskAction -Execute "conhost.exe" -Argument "--headless powershell.exe -NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File `"$scriptPath`""
  $triggerPeriodic = New-ScheduledTaskTrigger -Once -At (Get-Date).AddMinutes(2) -RepetitionInterval (New-TimeSpan -Hours 6)
  $triggerLogon = New-ScheduledTaskTrigger -AtLogOn -User "$env:USERDOMAIN\$env:USERNAME"
  $settings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -StartWhenAvailable
  Register-ScheduledTask -TaskName $TaskName -Action $action -Trigger @($triggerPeriodic, $triggerLogon) -Settings $settings -Force -ErrorAction Stop | Out-Null
  Write-Log "Automatic updates & Git checks enabled (Scheduled Task: $TaskName, logon + every 6h, silent)"
}

if ($RemoveAutoUpdate) {
  Unregister-ScheduledTask -TaskName $TaskName -Confirm:$false -ErrorAction SilentlyContinue
  Write-Log "Automatic updates disabled."
  exit 0
}

if ($SaveSettings) {
  Save-PortableSettings
  exit 0
}

if ($ApplySettings) {
  Apply-PortableSettings
}

$versionFile = Join-Path $T3State "desktop-last-started-version"
if (-not (Test-Path $versionFile)) {
  throw "Could not find installed T3 Code version at $versionFile. Launch T3 Code once first."
}
$Version = (Get-Content $versionFile -Raw).Trim()
$Tag = "v$Version"

New-Item -ItemType Directory -Force -Path $Work | Out-Null
$currentFile = Join-Path $Work "version"
$Current = if (Test-Path $currentFile) { (Get-Content $currentFile -Raw).Trim() } else { "" }

if (($Current -eq $Version) -and (Test-Path (Join-Path $Front "index.html")) -and (-not $Force)) {
  Write-ThemeMeta
  Write-Log "Already up to date for T3 Code $Version."
  if ($AutoUpdate) { Register-AutoUpdateTask }
  exit 0
}

if (-not (Get-Command "vp" -ErrorAction SilentlyContinue)) {
  $vpEnv = Join-Path $env:APPDATA "vite-plus\env.ps1"
  if (Test-Path $vpEnv) { . $vpEnv }
}

foreach ($cmd in @("vp", "git", "python")) {
  if (-not (Get-Command $cmd -ErrorAction SilentlyContinue)) {
    throw "Required tool '$cmd' is missing from PATH."
  }
}

Write-Log "Building Alex Theme for T3 Code $Version (currently built for: $(if ($Current) { $Current } else { 'none' }))"

$keepSrcEnabled = $KeepSrc -or ($env:ALEX_THEME_KEEP_SRC -eq "1")
$NormalizedPatch = Join-Path $Work "alex-theme.lf.patch"

try {
  if (-not (Test-Path (Join-Path $Src ".git"))) {
    git init -q $Src
    git -C $Src remote add origin $Upstream
  }

  git -C $Src rev-parse -q --verify "refs/tags/$Tag" *> $null
  if ($LASTEXITCODE -ne 0) {
    git -C $Src fetch -q --depth 1 origin tag $Tag
    if ($LASTEXITCODE -ne 0) { throw "No release tag $Tag found in T3 Code repository." }
  }

  git -C $Src checkout -q -f --detach $Tag
  git -C $Src clean -q -fd
  [System.IO.File]::WriteAllText($NormalizedPatch, ([System.IO.File]::ReadAllText($Patch) -replace "`r`n", "`n"), [System.Text.UTF8Encoding]::new($false))
  git -C $Src apply --3way $NormalizedPatch
  if ($LASTEXITCODE -ne 0) {
    git -C $Src checkout -q -f --detach $Tag
    git -C $Src clean -q -fd
    throw "Alex Theme patch does not apply cleanly to T3 Code $Version yet."
  }
  git -C $Src add -A
  git -C $Src -c user.name=alex-theme-for-t3code -c user.email=alex-theme-for-t3code@localhost commit -q --no-verify -m "Alex Theme for $Version"

  Write-Log "Installing dependencies..."
  Push-Location $Src
  $prevEap = $ErrorActionPreference
  $ErrorActionPreference = "Continue"
  try {
    vp i *> $null
    if ($LASTEXITCODE -ne 0) { throw "vp i failed." }
  } finally {
    $ErrorActionPreference = $prevEap
    Pop-Location
  }

  Write-Log "Adding translations..."
  $pyScript = @'
import json, sys
src, keys_path = sys.argv[1], sys.argv[2]
keys = json.load(open(keys_path, encoding="utf-8"))
for loc, vals in keys.items():
    path = f"{src}/apps/web/src/i18n/translations/{loc}.json"
    raw = open(path, encoding="utf-8").read().rstrip()
    current = json.loads(raw)
    extra = {k: v for k, v in vals.items() if k not in current}
    if not extra:
        continue
    body = ",\n".join(f'  "{k}": {json.dumps(v, ensure_ascii=False)}' for k, v in extra.items())
    raw = raw[:-1].rstrip() + ",\n" + body + "\n}\n"
    json.loads(raw)
    open(path, "w", encoding="utf-8").write(raw)
'@
  $pyScript | python - $Src $I18nKeys
  if ($LASTEXITCODE -ne 0) { throw "Failed to add translations." }

  Write-Log "Building frontend..."
  Push-Location $Web
  $prevEap = $ErrorActionPreference
  $ErrorActionPreference = "Continue"
  try {
    vp build *> $null
    if ($LASTEXITCODE -ne 0) { throw "vp build failed." }
  } finally {
    $ErrorActionPreference = $prevEap
    Pop-Location
  }

  Write-Log "Installing frontend..."
  if (Test-Path (Join-Path $Front "index.html")) {
    $prev = Join-Path $Work "frontend.previous"
    if (Test-Path $prev) { Remove-Item -Recurse -Force $prev }
    Copy-Item -Recurse -Force $Front $prev
  }
  if (Test-Path $Front) { Remove-Item -Recurse -Force $Front }
  Copy-Item -Recurse -Force (Join-Path $Web "dist") $Front
  Write-ThemeMeta
  Set-Content -Path $currentFile -Value $Version -Encoding UTF8
} finally {
  if (Test-Path $NormalizedPatch) { Remove-Item -Force $NormalizedPatch -ErrorAction SilentlyContinue }
  if (-not $keepSrcEnabled -and $Src -and ($Src -eq (Join-Path $Work "src")) -and (Test-Path $Src)) {
    Remove-Item -Recurse -Force $Src -ErrorAction SilentlyContinue
  }
}

Write-Log "Alex Theme installed for T3 Code $Version!"
if ($AutoUpdate) { Register-AutoUpdateTask }

Write-Host ""
Write-Host "Last step (once): in T3 Code, press Alt -> View -> Use Custom Frontend...,"
Write-Host "paste this folder and choose Trust and Use:"
Write-Host ""
Write-Host "  $Front"
Write-Host ""
