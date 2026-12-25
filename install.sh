#!/bin/zsh
# alex-theme-for-t3code: builds T3 Code's web frontend with Alex's custom theme & tweaks
# for the version of the desktop app you have installed, then installs it as a custom frontend.
#
#   ./install.sh                       install, or update after a T3 Code update
#   ./install.sh --force               rebuild even if already up to date
#   ./install.sh --keep-src            keep ~/.alex-theme-for-t3code/src after build (for debugging)
#   ./install.sh --auto-update         also rebuild automatically on each new T3 Code version
#   ./install.sh --remove-auto-update  stop the automatic rebuilds
#   ./install.sh --apply-settings      copy portable settings from config/ into ~/.t3/userdata
#   ./install.sh --save-settings       snapshot ~/.t3/userdata settings into config/
#
# Environment (optional):
#   T3_APP                path to the T3 Code app (default: Nightly, then Beta, then stable, in /Applications)
#   ALEX_THEME_HOME       working folder (default: ~/.alex-theme-for-t3code)
set -euo pipefail
export PATH="$HOME/.local/share/vite-plus/bin:$HOME/.vite-plus/bin:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin:$PATH"

REPO_DIR="${0:A:h}"
SCRIPT="${0:A}"
WORK="${ALEX_THEME_HOME:-$HOME/.alex-theme-for-t3code}"
SRC="$WORK/src"            # disposable checkout of T3 Code, managed by this script
FRONT="$WORK/frontend"     # the folder T3 Code loads
WEB="$SRC/apps/web"
UPSTREAM="${ALEX_THEME_UPSTREAM:-https://github.com/pingdotgg/t3code.git}"
PATCH="$REPO_DIR/patches/alex-theme.patch"
I18N_KEYS="$REPO_DIR/patches/alex-theme-i18n.json"
I18N_FILES=(apps/web/src/i18n/translations/en.json apps/web/src/i18n/translations/fr.json)
AUTO="${ALEX_THEME_AUTO:-0}"
LABEL="dev.alex-theme-for-t3code.update"
AGENT_PLIST="$HOME/Library/LaunchAgents/$LABEL.plist"
T3_STATE="$HOME/.t3/userdata"
CONFIG_DIR="$REPO_DIR/config"
SETTINGS_FILES=(client-settings.json settings.json keybindings.json)

log() { echo "$(date '+%F %T') $1"; }
notify() {
  /usr/bin/osascript -e "display notification \"$1\" with title \"Alex Theme for T3 Code\"" >/dev/null 2>&1 || true
}
fail() {
  log "✗ $1"
  if [[ "$AUTO" == "1" ]]; then
    local marker="$WORK/.failed-${VERSION:-unknown}"
    [[ -e "$marker" ]] || { notify "$1"; touch "$marker"; }
  fi
  exit 1
}

find_app() {
  if [[ -n "${T3_APP:-}" ]]; then echo "$T3_APP"; return; fi
  local app
  for app in "/Applications/T3 Code (Nightly).app" "/Applications/T3 Code (Beta).app" "/Applications/T3 Code.app" \
             "$HOME/Applications/T3 Code (Nightly).app" "$HOME/Applications/T3 Code (Beta).app" "$HOME/Applications/T3 Code.app"; do
    [[ -d "$app" ]] && { echo "$app"; return; }
  done
}
APP="$(find_app)"

xml_escape() { sed -e 's/&/\&amp;/g' -e 's/</\&lt;/g' -e 's/>/\&gt;/g' <<<"$1"; }

apply_agent_rules() {
  local rules_src="$CONFIG_DIR/global-agent-rules.md"
  [[ -f "$rules_src" ]] || return 0
  local target
  for target in \
    "$HOME/.codex/AGENTS.md" \
    "$HOME/.claude/CLAUDE.md" \
    "$HOME/.gemini/GEMINI.md"; do
    mkdir -p "${target:h}"
    cp "$rules_src" "$target"
  done
  # Also refresh any existing Antigravity private profile inside T3 Code so rules apply immediately.
  local agy_dir
  for agy_dir in "$T3_STATE"/providers/antigravity/*(N/); do
    ln -sf "$HOME/.gemini/GEMINI.md" "$agy_dir/GEMINI.md"
  done
  # Ensure Codex auto-compacts at 200k tokens without touching machine-specific [projects.*] entries.
  local codex_cfg="$HOME/.codex/config.toml"
  mkdir -p "${codex_cfg:h}"
  python3 - "$codex_cfg" <<'PY'
import pathlib, re, sys
p = pathlib.Path(sys.argv[1])
text = p.read_text() if p.exists() else ""
line = "model_auto_compact_token_limit = 200000"
if re.search(r"(?m)^\s*model_auto_compact_token_limit\s*=", text):
    text = re.sub(r"(?m)^\s*model_auto_compact_token_limit\s*=.*$", line, text, count=1)
else:
    m = re.search(r"(?m)^\[", text)
    text = (text[:m.start()] + line + "\n\n" + text[m.start():]) if m else (text.rstrip() + ("\n" if text.strip() else "") + line + "\n")
p.write_text(text)
PY
  log "✓ Applied global agent token-efficiency rules (Codex, Claude, Antigravity)"
}

apply_settings() {
  [[ -d "$CONFIG_DIR" ]] || fail "No config/ folder found in $REPO_DIR."
  mkdir -p "$T3_STATE"
  for file in "${SETTINGS_FILES[@]}"; do
    if [[ -f "$CONFIG_DIR/$file" ]]; then
      cp "$CONFIG_DIR/$file" "$T3_STATE/$file"
    fi
  done
  apply_agent_rules
  log "✓ Applied portable T3 Code settings from $CONFIG_DIR"
}

save_settings() {
  mkdir -p "$CONFIG_DIR"
  for file in "${SETTINGS_FILES[@]}"; do
    if [[ -f "$T3_STATE/$file" ]]; then
      cp "$T3_STATE/$file" "$CONFIG_DIR/$file"
    fi
  done
  log "✓ Saved portable T3 Code settings into $CONFIG_DIR"
}

# Writes frontend/alex-theme-meta.json with local vs remote Git commit status so the in-app badge knows when a newer version is on Git.
write_theme_meta() {
  [[ -d "$FRONT" ]] || return 0
  local local_sha="" remote_sha="" has_update="false"
  if [[ -d "$REPO_DIR/.git" ]]; then
    local_sha=$(git -C "$REPO_DIR" rev-parse --short HEAD 2>/dev/null || true)
    if git -C "$REPO_DIR" remote get-url origin >/dev/null 2>&1; then
      git -C "$REPO_DIR" fetch -q origin main 2>/dev/null || true
      remote_sha=$(git -C "$REPO_DIR" rev-parse --short origin/main 2>/dev/null || true)
      local local_full remote_full behind_count
      local_full=$(git -C "$REPO_DIR" rev-parse HEAD 2>/dev/null || true)
      remote_full=$(git -C "$REPO_DIR" rev-parse origin/main 2>/dev/null || true)
      if [[ -n "$local_full" && -n "$remote_full" && "$local_full" != "$remote_full" ]]; then
        behind_count=$(git -C "$REPO_DIR" rev-list --count HEAD..origin/main 2>/dev/null || echo "0")
        [[ "${behind_count:-0}" -gt 0 ]] && has_update="true"
      fi
    fi
  fi
  local checked_at update_cmd escaped_cmd
  checked_at=$(date -u '+%Y-%m-%dT%H:%M:%SZ')
  update_cmd="cd \"$REPO_DIR\" && git pull && ./install.sh --force --apply-settings --auto-update"
  escaped_cmd="${update_cmd//\\/\\\\}"
  escaped_cmd="${escaped_cmd//\"/\\\"}"
  cat >"$FRONT/alex-theme-meta.json" <<EOF
{"localCommit":"$local_sha","remoteCommit":"$remote_sha","hasRemoteUpdate":$has_update,"checkedAt":"$checked_at","platform":"darwin","updateCommand":"$escaped_cmd"}
EOF
}

install_agent() {
  [[ -n "$APP" ]] || fail "T3 Code app not found. Set T3_APP to its path."
  mkdir -p "$WORK" "${AGENT_PLIST:h}"
  local work_abs="${WORK:A}"
  local agent_script="$work_abs/install.sh"
  if [[ "$SCRIPT" != "$agent_script" ]]; then
    cp "$SCRIPT" "$agent_script"
    chmod +x "$agent_script"
  fi
  if [[ "$REPO_DIR/patches" != "$work_abs/patches" ]]; then
    rm -rf "$work_abs/patches"
    cp -R "$REPO_DIR/patches" "$work_abs/patches"
  fi
  cat >"$AGENT_PLIST" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key><string>$LABEL</string>
  <key>ProgramArguments</key>
  <array><string>/bin/zsh</string><string>$(xml_escape "$agent_script")</string></array>
  <key>EnvironmentVariables</key>
  <dict>
    <key>ALEX_THEME_AUTO</key><string>1</string>
    <key>ALEX_THEME_HOME</key><string>$(xml_escape "$work_abs")</string>
    <key>T3_APP</key><string>$(xml_escape "$APP")</string>
  </dict>
  <key>WatchPaths</key>
  <array>
    <string>$(xml_escape "$APP")/Contents/Info.plist</string>
    <string>$(xml_escape "$T3_STATE")/desktop-last-started-version</string>
  </array>
  <key>StartInterval</key><integer>21600</integer>
  <key>RunAtLoad</key><true/>
  <key>LowPriorityIO</key><true/>
  <key>Nice</key><integer>10</integer>
  <key>StandardOutPath</key><string>$(xml_escape "$work_abs")/update.log</string>
  <key>StandardErrorPath</key><string>$(xml_escape "$work_abs")/update.log</string>
</dict>
</plist>
EOF
  launchctl bootout "gui/$(id -u)/$LABEL" 2>/dev/null || true
  launchctl bootstrap "gui/$(id -u)" "$AGENT_PLIST"
  log "✓ Automatic updates on. Log: $work_abs/update.log"
}

remove_agent() {
  launchctl bootout "gui/$(id -u)/$LABEL" 2>/dev/null || true
  rm -f "$AGENT_PLIST"
  log "✓ Automatic updates off."
}

WANT_AGENT=0
FORCE=0
KEEP_SRC="${ALEX_THEME_KEEP_SRC:-0}"
WANT_APPLY_SETTINGS=0
WANT_SAVE_SETTINGS=0
for arg in "$@"; do
  case "$arg" in
    --force) FORCE=1 ;;
    --keep-src) KEEP_SRC=1 ;;
    --auto-update) WANT_AGENT=1 ;;
    --remove-auto-update) remove_agent; exit 0 ;;
    --apply-settings) WANT_APPLY_SETTINGS=1 ;;
    --save-settings) WANT_SAVE_SETTINGS=1 ;;
    -h|--help) sed -n '2,14p' "$SCRIPT" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "Unknown option: $arg"; exit 2 ;;
  esac
done

if [[ "$WANT_SAVE_SETTINGS" == "1" ]]; then
  save_settings
  exit 0
fi

[[ "$WANT_APPLY_SETTINGS" == "1" ]] && apply_settings

if [[ -n "$APP" && -f "$APP/Contents/Info.plist" ]]; then
  VERSION=$(/usr/libexec/PlistBuddy -c "Print CFBundleShortVersionString" "$APP/Contents/Info.plist" 2>/dev/null || true)
fi
[[ -n "${VERSION:-}" ]] || VERSION=$(cat "$T3_STATE/desktop-last-started-version" 2>/dev/null || true)
[[ -n "${VERSION:-}" ]] || fail "Can't find the installed T3 Code version. Set T3_APP to the app's path."
TAG="v$VERSION"

mkdir -p "$WORK"
CURRENT=$(cat "$WORK/version" 2>/dev/null || true)
if [[ "$CURRENT" == "$VERSION" && -f "$FRONT/index.html" && "$FORCE" == "0" ]]; then
  write_theme_meta
  log "Already up to date for T3 Code $VERSION."
  [[ "$WANT_AGENT" == "1" ]] && install_agent
  exit 0
fi

command -v vp >/dev/null || fail "Vite+ (vp) is missing. Install it with: curl -fsSL https://vite.plus | bash"
command -v git >/dev/null || fail "git is missing. Install the Xcode command line tools: xcode-select --install"
command -v python3 >/dev/null || fail "python3 is missing. Install the Xcode command line tools: xcode-select --install"

LOCK="$WORK/.running"
if ! mkdir "$LOCK" 2>/dev/null; then
  log "Another update is already running."; exit 0
fi
cleanup() {
  if [[ "$KEEP_SRC" == "1" ]]; then
    [[ -d "$SRC/.git" ]] && git -C "$SRC" checkout -q -- "${I18N_FILES[@]}" 2>/dev/null || true
  elif [[ -n "$SRC" && "$SRC" == "$WORK/src" && -d "$SRC" ]]; then
    rm -rf "$SRC" 2>/dev/null || true
  fi
  rmdir "$LOCK" 2>/dev/null || true
}
trap cleanup EXIT

log "→ T3 Code $VERSION (theme currently built for: ${CURRENT:-none})"

if [[ ! -d "$SRC/.git" ]]; then
  git init -q "$SRC"
  git -C "$SRC" remote add origin "$UPSTREAM"
fi

log "→ Downloading T3 Code $VERSION's source"
if ! git -C "$SRC" fetch -q --depth 1 origin tag "$TAG" 2>/dev/null; then
  [[ "$AUTO" == "1" ]] && { log "Tag $TAG isn't published yet, will retry later."; exit 0; }
  fail "No release tag $TAG in T3 Code's repository (local or preview build?)."
fi

git -C "$SRC" checkout -q -f --detach "$TAG"
git -C "$SRC" clean -q -fd
if ! git -C "$SRC" apply --3way "$PATCH" 2>/dev/null; then
  git -C "$SRC" checkout -q -f --detach "$TAG"
  git -C "$SRC" clean -q -fd
  fail "Alex Theme doesn't apply cleanly to T3 Code $VERSION yet. Your current frontend is unchanged."
fi
git -C "$SRC" add -A
git -C "$SRC" -c user.name=alex-theme-for-t3code -c user.email=alex-theme-for-t3code@localhost \
  commit -q --no-verify -m "Alex Theme for $VERSION"

log "→ Installing dependencies"
(cd "$SRC" && vp i >/dev/null 2>&1) || fail "Dependency install failed for $VERSION."

log "→ Adding translations"
python3 - "$SRC" "$I18N_KEYS" <<'PY' || fail "Couldn't add the card's translations."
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
PY

log "→ Checking custom theme against this version"
CHANGED_TS_FILES=(${(f)"$(git -C "$SRC" diff --name-only "$TAG" HEAD -- '*.ts' '*.tsx')"})
if (( ${#CHANGED_TS_FILES[@]} > 0 )); then
  (cd "$SRC" && vp run check "${CHANGED_TS_FILES[@]}" >/dev/null 2>&1) \
    || fail "Checks fail on T3 Code $VERSION. Your current frontend is unchanged."
fi

log "→ Building"
(cd "$WEB" && vp build >/dev/null 2>&1) || fail "Build failed on T3 Code $VERSION. Your current frontend is unchanged."

log "→ Installing (T3 Code reloads its window)"
if [[ -f "$FRONT/index.html" ]]; then
  rm -rf "$WORK/frontend.previous"
  cp -R "$FRONT" "$WORK/frontend.previous"
fi
mkdir -p "$FRONT"
rsync -a --exclude index.html "$WEB/dist/" "$FRONT/"
write_theme_meta
cp "$WEB/dist/index.html" "$FRONT/index.html"
rsync -a --delete --exclude alex-theme-meta.json "$WEB/dist/" "$FRONT/"
echo "$VERSION" >"$WORK/version"
rm -f "$WORK"/.failed-*(N)
log "✓ Alex Theme installed for T3 Code $VERSION"
[[ "$AUTO" == "1" ]] && notify "Alex Theme updated for T3 Code $VERSION."

[[ "$WANT_AGENT" == "1" ]] && install_agent

if ! grep -qF "\"$FRONT\"" "$T3_STATE/desktop-settings.json" 2>/dev/null; then
  cat <<EOF

Last step, once: in T3 Code, open View → Use Custom Frontend…,
paste this folder and choose Trust and Use:

  $FRONT

EOF
fi
exit 0
