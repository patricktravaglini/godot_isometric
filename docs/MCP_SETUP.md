# Guida Setup: Server MCP di Godot (`godot-mcp-runtime`)

Questa guida spiega come installare e configurare il server MCP di Godot su un nuovo computer per lavorare a questo progetto con Antigravity (o un'altra chat/agente).

---

## Istruzioni rapide per un agente / altra chat

Se stai leggendo questo file da una nuova chat su un altro PC, esegui in ordine:

1. Verifica i prerequisiti (`node -v` >= `20.0.0` e la presenza di Godot **4.8**).
2. Installa globalmente `godot-mcp-runtime` con `npm install -g godot-mcp-runtime` (se non già presente) e ricava il percorso di `dist/index.js` tramite `npm root -g`.
3. Trova il percorso dell'eseguibile Godot **4.8** (su Windows preferisci il binario `*_console.exe`).
4. Leggi `~/.gemini/config/mcp_config.json` (se esiste) e **aggiungi/aggiorna** la chiave `"godot"` dentro `"mcpServers"` **senza cancellare** eventuali altri server già presenti. Se il file non esiste, crealo.
5. Chiedi all'utente di riaprire Antigravity / verificare **Additional Options (...) > MCP Servers**, poi testa uno strumento come `check_project`, `get_project_files` o `validate`.

---

## Prerequisiti

- **Node.js `>= 20.0.0`**: verifica con `node -v`.
- **Godot 4.8** (`Forward Plus`, coerente con `project.godot`):
  - **Windows**: installabile ad esempio tramite WinGet:
    ```powershell
    winget install GodotEngine.GodotEngine
    ```
    Imposta `GODOT_PATH` sul binario `*_console.exe` (es. `Godot_v4.8-stable_win64_console.exe`) così stdout e stderr vengono catturati correttamente.
  - **macOS / Linux**: usa il percorso del binario Godot 4.8 (es. `/Applications/Godot.app/Contents/MacOS/Godot` o `/usr/local/bin/godot`).

---

## Step 1 — Installazione del server MCP

Il progetto usa il pacchetto npm **`godot-mcp-runtime`** (testato con `v4.0.1`, repo: <https://github.com/Erodenn/godot-mcp-runtime>).

```bash
npm install -g godot-mcp-runtime
```

Per trovare dinamicamente il file di avvio:

```bash
npm root -g
```

Il percorso dello script sarà:

- **Windows**: `<npm_root_g>\godot-mcp-runtime\dist\index.js`
- **macOS / Linux**: `<npm_root_g>/godot-mcp-runtime/dist/index.js`

---

## Step 2 — Trovare `GODOT_PATH`

### Windows (PowerShell)

```powershell
# Cerca nei pacchetti WinGet
Get-ChildItem "$env:LOCALAPPDATA\Microsoft\WinGet\Packages" -Filter "Godot*_console.exe" -Recurse -ErrorAction SilentlyContinue | Select-Object -ExpandProperty FullName

# Oppure nel PATH di sistema
Get-Command godot* -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Source
```

### macOS / Linux

```bash
which godot || ls /Applications/Godot.app/Contents/MacOS/Godot 2>/dev/null
```

---

## Step 3 — Configurazione di Antigravity (`mcp_config.json`)

Il file di configurazione globale di Antigravity si trova in:

- **Windows**: `%USERPROFILE%\.gemini\config\mcp_config.json`
- **macOS / Linux**: `~/.gemini/config/mcp_config.json`

> **Importante**: se il file esiste già, **unisci (merge)** la chiave `"godot"` dentro `"mcpServers"` senza rimuovere gli altri server MCP configurati.

Template JSON:

```json
{
  "mcpServers": {
    "godot": {
      "command": "node",
      "args": [
        "<PERCORSO_NPM_ROOT_G>/godot-mcp-runtime/dist/index.js"
      ],
      "env": {
        "GODOT_PATH": "<PERCORSO_ESEGUIBILE_GODOT_4_8>",
        "GODOT_MCP_DISABLE_ELICITATION": "true"
      }
    }
  }
}
```

Note:

- **Escape su Windows**: nei percorsi JSON raddoppia i backslash (`\\`), oppure usa slash normali (`/`).
- **`GODOT_MCP_DISABLE_ELICITATION`**: impostato a `"true"` per evitare prompt di conferma interattivi (elicitation) sui client che non li supportano/mostrano.

---

## Step 4 — Verifica

1. Riavvia Antigravity o apri una nuova chat.
2. Puoi controllare lo stato del server in **Additional Options (...) > MCP Servers**.
3. Verifica che gli strumenti del server `godot` siano disponibili e funzionanti eseguendo una chiamata innocua, ad esempio:
   - `check_project`
   - `get_project_files`
   - `validate`

---

## Note sul repository

- Le cartelle `.mcp/` (screenshot temporanei del runtime MCP) e `.godot/` (cache locale dell'engine) sono già escluse in `.gitignore`.
- Alla prima apertura del progetto su un nuovo PC, Godot rigenererà automaticamente `.godot/`.
