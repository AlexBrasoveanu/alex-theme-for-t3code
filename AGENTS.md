# Alex Theme for T3 Code — AI Agent Rules

## Mandatory post-change rule
After **every** modification to this theme, its patches (`patches/`), installers (`install.sh`, `install.ps1`), or exported T3 Code settings (`config/`):
1. Verify and rebuild the custom frontend cleanly (`~/.alex-theme-for-t3code/install.sh --force` on macOS or `install.ps1 -Force` on Windows).
2. **Always ask Alex explicitly** whether he wants to commit and push the changes to Git (`AlexBrasoveanu/alex-theme-for-t3code`). Never push silently without asking, and never forget to ask.

## Security & privacy
- Never commit secrets, auth tokens, `clerk-tokens.json`, `secrets/`, `statev2.sqlite`, `desktop-settings.json`, or machine-specific IDs.
- Only portable UI preferences (`config/client-settings.json`, `config/settings.json`, `config/keybindings.json`) belong in `config/`.
