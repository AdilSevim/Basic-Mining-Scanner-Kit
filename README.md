# Basic Mining Scanner Kit — Quick Start (EN)

This kit helps you **detect** and **safely neutralize** unauthorized crypto‑mining (coinminer) activity on your computer.
It includes scripts for both Windows (PowerShell) and Linux/macOS (Bash).

## Contents
- `detect_miner_windows.ps1` — Windows PowerShell scanner + cleaner
- `detect_miner_windows_compat.ps1` — **PowerShell 5.1 compatible** version (recommended on legacy systems)
- `detect_miner_unix.sh` — Linux/macOS scanner + cleaner
- `README_EN.md` — this guide


---

## Requirements
- **Windows:** PowerShell 5.1 or **PowerShell 7+** (PS7 recommended). Run as **Administrator**.
- **Linux/macOS:** Terminal with basic admin privileges (sudo).

---

## Setup
1. Download and **extract** (unzip) the archive to a folder.
2. Follow the instructions for your OS below.

---

## Windows Usage

### A) PowerShell 5.1 (Compatible script)
1. Open PowerShell **as Administrator**.
2. Allow scripts for this session:
   ```powershell
   Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass -Force
   ```
3. Go to the script folder and remove the file block:
   ```powershell
   cd "<path_to_folder>"
   Unblock-File .\detect_miner_windows_compat.ps1
   ```
4. **Scan only:**
   ```powershell
   .\detect_miner_windows_compat.ps1 -ScanOnly
   ```
5. **Clean known miners (optional):**
   ```powershell
   .\detect_miner_windows_compat.ps1 -Clean
   ```

### B) PowerShell 7+ (pwsh)
1. If PS7 is installed, you can run the original script:
   ```powershell
   pwsh -NoLogo -NoProfile -ExecutionPolicy Bypass -File .\detect_miner_windows.ps1 -ScanOnly
   # or (inside a PS7 session)
   .\detect_miner_windows.ps1 -ScanOnly
   ```
2. To clean:
   ```powershell
   .\detect_miner_windows.ps1 -Clean
   ```

**Outputs (Windows):**
- Report: `C:\Users\<user>\Desktop\MiningScan_<timestamp>.txt`
- Quarantine folder (clean mode): `C:\Quarantine_Miner`

---

## Linux / macOS Usage
1. Make the script executable:
   ```bash
   chmod +x detect_miner_unix.sh
   ```
2. **Scan only:**
   ```bash
   ./detect_miner_unix.sh scan
   ```
3. **Clean known miners (may require sudo):**
   ```bash
   sudo ./detect_miner_unix.sh clean
   ```

**Outputs (Linux/macOS):**
- Report: `~/MiningScan_<timestamp>.txt`
- Quarantine folder: `~/Quarantine_Miner`

---

## What It Does / Doesn’t Do
**Does:**
- Searches for **known miner names**: `xmrig`, `nbminer`, `t-rex`, `phoenixminer`, `lolminer`, `ethminer`, `nicehash`, and others.
- Lists **high‑CPU** processes.
- Checks active TCP connections to common mining pool ports: **3333, 4444, 5555, 6666, 7777, 14444, 3334, 13531, 16859, 18080, 18081, 19999**.
- In clean mode: **stops matched processes**, **disables matched startup/services**, **moves files to quarantine**.

**Doesn’t:**
- Auto‑delete unknown apps. It **reports** suspicious but unrecognized items to avoid false positives.

---

## Troubleshooting (FAQ)
**1) “ParserError: Unexpected token '??'”**  
Windows PowerShell 5.1 doesn’t support `??`. Use `detect_miner_windows_compat.ps1` or run with PowerShell 7.

**2) “Access denied” / permission errors**  
Run PowerShell **as Administrator** and enable execution for the session:
```powershell
Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass -Force
```

**3) “Expand-Archive not found”**  
Use the fallback:
```powershell
tar -xf .\mining_scanner_kit*.zip -C .
```

**4) After cleaning, what next?**  
**Reboot**, then run a **full antivirus/antimalware scan** (e.g., Microsoft Defender, Malwarebytes).

**5) False positive – how to restore?**  
Move the file back from the quarantine folder or reinstall the legitimate application.

---

## Security Tips
- Keep OS, GPU drivers, and browsers **up to date**.
- Review browser extensions regularly; remove unknown ones.
- If Windows Defender was disabled unexpectedly, **re‑enable** it and run a **Full Scan**.

---

## Version
- **v0.31** — Added PowerShell 5.1 compatible script (`detect_miner_windows_compat.ps1`).


**Developed by:** Adil Sevim  
**Website:** adilsevim.com  
**License:** MIT (see LICENSE)