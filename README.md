# Alex Theme for T3 Code

Personal custom frontend, subscription-focused UI tweaks, and portable settings for **T3 Code** (macOS & Windows).

## What's included
- **Sidebar Usage Card (Compact A1)**: brand colors for Codex (`#10a37f`), Claude (`#d97757`), and Gemini (`#4285f4`), smooth percentage blend toward red (`30% → 0%`), `5h` & `7d` countdowns without hover, "Best headroom" indicator, and minimal reset/budget hover tooltips.
- **Clean Chat Workspace**: Thread details panel hidden by default (`⌘+Shift+B` to toggle), Voice mode hidden, duplicate permissions strip removed.
- **2-Row Native Composer Footer**:
  - Row 1: Attach file · Compact icon + live context % (with rich context hover tooltip) · native Permissions selector · Send button.
  - Row 2: Auto-updating quick model selector (2 models per provider with brand icons) · smart 3-level Thinking bar + native `▾` dropdown for extra levels · native `⋯` full model picker aligned under Send.
  - Every new thread defaults to **Medium** thinking across all providers.
- **Git Update Notification**: top-right in-app notification when a newer version is available on Git.
- **Portable T3 Code Settings**: `config/client-settings.json`, `config/settings.json`, `config/keybindings.json`.

## Install on macOS
```sh
git clone https://github.com/AlexBrasoveanu/alex-theme-for-t3code.git ~/.alex-theme-for-t3code
~/.alex-theme-for-t3code/install.sh --auto-update --apply-settings
```
Then once in T3 Code: **View → Use Custom Frontend…** → `~/.alex-theme-for-t3code/frontend` → **Trust and Use**.

## Install on Windows (PowerShell)
Prerequisites: `git`, `python3`, and [Vite+](https://viteplus.dev/guide/) (`vp`).
```powershell
git clone https://github.com/AlexBrasoveanu/alex-theme-for-t3code.git "$env:USERPROFILE\.alex-theme-for-t3code"
& "$env:USERPROFILE\.alex-theme-for-t3code\install.ps1" -AutoUpdate -ApplySettings
```
Then once in T3 Code (press `Alt` to show the menu bar): **View → Use Custom Frontend…** → `%USERPROFILE%\.alex-theme-for-t3code\frontend` → **Trust and Use**.

## Updating from Git on another machine
- **macOS:** `cd ~/.alex-theme-for-t3code && git pull && ./install.sh --force --apply-settings`
- **Windows:** `cd "$env:USERPROFILE\.alex-theme-for-t3code"; git pull; .\install.ps1 -Force -ApplySettings`

## Saving updated T3 Code settings back to Git
- **macOS:** `~/.alex-theme-for-t3code/install.sh --save-settings`
- **Windows:** `& "$env:USERPROFILE\.alex-theme-for-t3code\install.ps1" -SaveSettings`
