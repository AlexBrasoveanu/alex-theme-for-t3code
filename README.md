# Alex Theme for T3 Code

Temă custom, optimizată pentru **subscriptions (Codex, Claude, Gemini)**, împreună cu setările portabile pentru **T3 Code** (macOS & Windows).

---

## Ce include
- **Sidebar Usage Card (Compact A1):**
  - Culori de brand pentru **Codex** (`#10a37f`), **Claude** (`#d97757`) și **Gemini** (`#4285f4`).
  - Bare subțiri solide (fără hașură, track gri închis pentru dark mode), iconițe Lucide pentru `5h` (`Timer`) și `7d` (`CalendarDays`), procentaj (cu tranziție lină spre roșu sub 30%) urmat de countdown-ul de resetare (cu etichetă `↻ Reset in` în header), și separator fin între provideri.
  - Indicator „Most available” pe providerul cu cea mai multă marjă și tooltip structurat cu durata detaliată și ora/ziua exactă de reset (`Resets in X hours and Y minutes, today at HH:MM`).
- **Chat curat & ergonomic:**
  - Panoul *Thread details* ascuns implicit (`⌘ + Shift + B` / `Ctrl + Shift + B` pentru toggle).
  - *Voice mode* ascuns și duplicatul *Permissions* eliminat.
  - **Footer pe 2 rânduri în composer:**
    - **Rândul 1:** Attach file · Compact + procentaj live de context (cu tooltip detaliat pe hover) · selector nativ de Permissions · buton Send.
    - **Rândul 2:** Selector rapid auto-updating (2 modele per provider cu iconițele de brand) · Thinking inteligent (3 niveluri directe + dropdown `▾` pentru restul) · picker-ul nativ complet `⋯`.
  - Orice chat/thread nou pornește automat pe thinking **Med (Medium)**, indiferent de provider.
- **Notificare automată în aplicație:**
  - Când există un commit mai nou pe Git, apare automat în **dreapta-sus a ferestrei** badge-ul clicabil **`New version available`** — un click pornește automat `git pull` + rebuild în terminalul integrat (sau copiază comanda în clipboard dacă ești pe un thread fără terminal local).
- **Setări portabile (`config/`):**
  - `config/client-settings.json`, `config/settings.json`, `config/keybindings.json` (fără secrete, tokeni sau date specifice mașinii).

---

## Cerințe (pe orice calculator nou)

### macOS
1. **T3 Code Desktop** (Nightly, Beta sau Stable) instalat și deschis cel puțin o dată.
2. **Xcode Command Line Tools** (`git` și `python3`):
   ```sh
   xcode-select --install
   ```
3. **Vite+** (`vp`):
   ```sh
   curl -fsSL https://vite.plus | bash
   ```
4. **Acces la repo-ul privat GitHub** (via `gh auth login` sau SSH key / GitHub credential helper).

### Windows
1. **T3 Code Desktop** instalat și deschis cel puțin o dată (ca să creeze `%USERPROFILE%\.t3\userdata\desktop-last-started-version`).
2. **Git for Windows** (`git`) și **Python 3** (`python`) în `PATH`.
3. **Vite+** (`vp`) instalat conform [viteplus.dev/guide](https://viteplus.dev/guide/).
4. **Acces la repo-ul privat GitHub** (via `gh auth login` sau Git Credential Manager).

---

## Instalare și configurare (prima dată pe un calculator)

### macOS
```sh
git clone https://github.com/AlexBrasoveanu/alex-theme-for-t3code.git ~/.alex-theme-for-t3code
~/.alex-theme-for-t3code/install.sh --auto-update --apply-settings
```

După ce se termină build-ul (~1 minut), **o singură dată** în T3 Code:
1. Deschide din meniul de sus: **View → Use Custom Frontend…**
2. Lipește calea:
   ```text
   /Users/<userul-tau>/.alex-theme-for-t3code/frontend
   ```
   *(scriptul afișează calea exactă la final)*
3. Apasă **Trust and Use**.

### Windows (PowerShell)
```powershell
git clone https://github.com/AlexBrasoveanu/alex-theme-for-t3code.git "$env:USERPROFILE\.alex-theme-for-t3code"
& "$env:USERPROFILE\.alex-theme-for-t3code\install.ps1" -AutoUpdate -ApplySettings
```

După ce se termină build-ul, **o singură dată** în T3 Code:
1. Apasă **`Alt`** pentru a afișa bara de meniu, apoi **View → Use Custom Frontend…**
2. Lipește calea afișată de script:
   ```text
   C:\Users\<userul-tau>\.alex-theme-for-t3code\frontend
   ```
3. Apasă **Trust and Use**.

---

## Actualizare când apare badge-ul „New version available”

### macOS
```sh
cd ~/.alex-theme-for-t3code && git pull && ./install.sh --force --apply-settings --auto-update
```

### Windows (PowerShell)
```powershell
cd "$env:USERPROFILE\.alex-theme-for-t3code"; git pull; .\install.ps1 -Force -ApplySettings -AutoUpdate
```

*(T3 Code se reîncarcă automat imediat ce build-ul nou e gata, badge-ul din dreapta-sus dispare, iar `--auto-update` / `-AutoUpdate` reîmprospătează automat și task-ul de fundal — LaunchAgent pe macOS / Scheduled Task pe Windows.)*

---

## Sincronizarea setărilor T3 Code

- **Salvează setările curente din T3 Code în repo** (apoi faci `git commit` + `git push`):
  - macOS: `~/.alex-theme-for-t3code/install.sh --save-settings`
  - Windows: `& "$env:USERPROFILE\.alex-theme-for-t3code\install.ps1" -SaveSettings`
- **Aplică setările din repo pe calculatorul curent** (fără rebuild):
  - macOS: `~/.alex-theme-for-t3code/install.sh --apply-settings`
  - Windows: `& "$env:USERPROFILE\.alex-theme-for-t3code\install.ps1" -ApplySettings`

---

## Auto-update (cum funcționează)
- **macOS:** un LaunchAgent (`dev.alex-theme-for-t3code.update`) urmărește versiunea aplicației T3 Code și rulează la fiecare 6 ore (complet în fundal) — rebuilduiește automat tema când se actualizează T3 Code și verifică dacă există un commit nou pe `origin/main`. Log: `~/.alex-theme-for-t3code/update.log`.
- **Windows:** un Scheduled Task (`AlexThemeForT3CodeUpdate`) rulează silențios în fundal (`conhost.exe --headless`) la logon și la fiecare 6 ore pentru rebuild automat la update-urile T3 Code și verificarea versiunii noi pe Git.

---

## Dezinstalare
1. În T3 Code, alege **View → Restore Bundled Frontend**.
2. Oprește auto-update-ul:
   - macOS: `~/.alex-theme-for-t3code/install.sh --remove-auto-update`
   - Windows: `& "$env:USERPROFILE\.alex-theme-for-t3code\install.ps1" -RemoveAutoUpdate`
3. Șterge folderul `~/.alex-theme-for-t3code` (sau `%USERPROFILE%\.alex-theme-for-t3code`).
