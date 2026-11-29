# Find Forever + wire Atlas invites (Windows)

Your Forever install is **not** at  
`C:\Program Files (x86)\World of Warcraft\_forever_`  
(that’s why `cd` failed).

## 1) Find where Pactboard actually is

In **Command Prompt**:

```bat
dir /s /b "%USERPROFILE%\Pactboard.toc" 2>nul
dir /s /b "C:\Pactboard.toc" 2>nul
dir /s /b "D:\Pactboard.toc" 2>nul
dir /s /b "E:\Pactboard.toc" 2>nul
```

Or in **PowerShell** (faster):

```powershell
Get-PSDrive -PSProvider FileSystem | ForEach-Object {
  Get-ChildItem -Path ($_.Root) -Filter Pactboard.toc -Recurse -ErrorAction SilentlyContinue -Depth 8 |
    Where-Object { $_.FullName -match 'Interface\\AddOns\\Pactboard' } |
    Select-Object -ExpandProperty FullName
}
```

You want a path that looks like:

```
X:\...\something\_forever_\Interface\AddOns\Pactboard\Pactboard.toc
```

The Forever root (`wowDir`) is the folder that **contains** `Interface` (usually the `_forever_` folder).

## 2) Run the bridge from your Desktop project

You already have the project here:

```bat
cd /d "%USERPROFILE%\OneDrive\Desktop\Chain Reactor ITCH\Pactboard\companion"
copy config.example.json config.json
notepad config.json
```

Paste your bot token / guild / channels / secret (same as before).

Then either:

```bat
node setup-wowdir.mjs "X:\full\path\to\_forever_"
```

(use the Forever root you found in step 1)

or edit `config.json` and set:

```json
"wowDir": "X:\\full\\path\\to\\_forever_"
```

## 3) Start the bridge and confirm

```bat
node pactboard-bridge.mjs
```

You **must** see:

```
Atlas InviteDrop target(s) [Forever AddOns]:
  X:\...\Interface\AddOns\Pactboard
```

If you see `Atlas sync OFF`, `wowDir` is still wrong.

## 4) Test

Discord: `!pact invite Testname`  
Game: `/pact invites` or Atlas ( `/reload` once if needed )

Also update the in-game addon to **3.26.0+** so it can read `InviteDrop.lua`.
