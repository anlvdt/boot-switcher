# ⚡ Boot Switcher — One-Click UEFI/Legacy Boot Manager

<p align="center">
  <img src="https://img.shields.io/badge/platform-Windows%2010%2F11-0078D6?style=for-the-badge&logo=windows" />
  <img src="https://img.shields.io/badge/language-PowerShell-5391FE?style=for-the-badge&logo=powershell" />
  <img src="https://img.shields.io/badge/license-MIT-green?style=for-the-badge" />
  <img src="https://img.shields.io/badge/dependencies-zero-brightgreen?style=for-the-badge" />
</p>

**One-click boot target switcher for dual-boot systems.** No more fumbling with BIOS menus, boot keys, or copying GUIDs manually.

Just click **"Boot UEFI"** or **"Boot Legacy"** → confirm → reboot. Done.

---

## 🎯 Problem

Switching boot targets on dual-boot systems is tedious:
1. Restart the PC
2. Spam F2/F12/DEL to enter BIOS/Boot Menu
3. Navigate menus to select the right drive
4. Boot

Or with command line:
```cmd
bcdedit /enum firmware          → find the GUID
bcdedit /set {fwbootmgr} bootsequence {GUID}  → set it
shutdown /r /t 0                → reboot
```

**Boot Switcher automates all of this into a single click.**

---

## 📖 Background — Manual Methods

### Command Line (CMD)

Bạn có thể sử dụng lệnh Command Line để thiết lập **"BootNext"** và boot vào ổ đĩa mong muốn mà không cần phải nhấn phím Boot Menu:

1. Mở **Command Prompt (CMD)** với quyền **Administrator**
2. Chạy lệnh liệt kê danh sách các ổ đĩa UEFI:
   ```cmd
   bcdedit /enum firmware
   ```
3. Sao chép mã **GUID** của ổ đĩa mong muốn (ví dụ: `{12345678-abcd-...}`)
4. Thiết lập boot vào ổ đĩa đó:
   ```cmd
   bcdedit /set {fwbootmgr} bootsequence {GUID}
   ```
5. Khởi động lại máy — hệ thống sẽ boot vào ổ đĩa đã chọn **một lần duy nhất**, sau đó tự động trở lại boot vào ổ đĩa chính như bình thường.

### BOOTICE (GUI Alternative)

Ngoài ra, bạn cũng có thể sử dụng chương trình **[BOOTICE](https://www.majorgeeks.com/files/details/bootice.html)** để thiết lập boot vào ổ đĩa mong muốn mà không cần sử dụng lệnh Command Line. BOOTICE cho phép người dùng chọn ổ đĩa mong muốn và thiết lập boot vào đó chỉ trong một lần, sau đó sẽ trở lại boot vào ổ đĩa chính như bình thường.

### ⚡ Why Boot Switcher?

**Boot Switcher tự động hoá toàn bộ quy trình trên** — không cần mở CMD, không cần copy GUID, không cần cài thêm phần mềm. Chỉ cần **một click** vào nút UEFI hoặc Legacy.

---

## ✨ Features

| Feature | Description |
|---------|-------------|
| 🔵 **UEFI Boot** | One-click boot into any UEFI entry |
| 🟠 **Legacy Boot** | One-click boot into Legacy/CSM entries |
| 🔄 **One-time switch** | Automatically reverts to default after one boot |
| 🛡️ **Auto-elevate** | Requests Administrator privileges via UAC |
| 📋 **Auto-detect** | Scans `bcdedit /enum firmware` automatically |
| 🎯 **Smart classify** | Distinguishes UEFI vs Legacy entries by path/description |
| 📦 **Zero dependencies** | Pure PowerShell + WPF. No installs needed |
| 🖥️ **Portable EXE** | Can be compiled to standalone `.exe` |

---

## 🚀 Quick Start

### Option 1: Run directly (PowerShell)
```powershell
# Download and run
powershell -ExecutionPolicy Bypass -File BootNextManager.ps1
```

### Option 2: Right-click → Run with PowerShell
Just right-click `BootNextManager.ps1` and select **"Run with PowerShell"**.

### Option 3: Compile to EXE
```cmd
# Double-click Build-EXE.bat (runs as Admin)
# Output: BootNextManager.exe — fully portable, double-click to run
```

---

## 🖼️ Interface

```
┌─────────────────────────────────────────┐
│          ⚡ BOOT SWITCHER               │
│        Currently booted: UEFI           │
│    UEFI: 3 entries | Legacy: 1 entry    │
│                                         │
│   ┌───────────┐    ┌────────────────┐   │
│   │           │    │                │   │
│   │    🔵     │    │      🟠       │   │
│   │ BOOT UEFI │    │ BOOT LEGACY   │   │
│   │ Windows 11│    │ Ubuntu 20.04  │   │
│   │           │    │               │   │
│   └───────────┘    └────────────────┘   │
│                                         │
│   ☑ Auto-reboot after setting  🔄Rescan │
└─────────────────────────────────────────┘
```

- **Single entry per mode** → Shows the entry name directly on the button
- **Multiple entries per mode** → Shows a dropdown to pick which one
- **No entries for a mode** → Button is disabled with explanation

---

## 📋 How It Works

```mermaid
graph LR
    A[Launch] --> B[Auto-elevate to Admin]
    B --> C[bcdedit /enum firmware]
    C --> D[Parse & classify entries]
    D --> E{User clicks}
    E -->|Boot UEFI| F[Set bootsequence]
    E -->|Boot Legacy| F
    F --> G[shutdown /r /t 2]
    G --> H[Boot into target]
    H --> I[Auto-revert to default]
```

### Under the hood
1. Runs `bcdedit /enum firmware` to list all firmware boot entries
2. Classifies each entry as **UEFI** or **Legacy** based on:
   - EFI path (`.efi`, `EFI\`) → UEFI
   - BBS path, `bootmgr`, or legacy keywords → Legacy
   - Description prefixes (`UEFI:`, `Legacy:`) → explicit
3. User clicks a button → runs `bcdedit /set {fwbootmgr} bootsequence {GUID}`
4. This sets a **one-time boot target** — after booting, it automatically reverts

---

## ⚙️ Requirements

| Requirement | Details |
|------------|---------|
| **OS** | Windows 10 / 11 |
| **Firmware** | UEFI with optional CSM |
| **Privileges** | Administrator (auto-requested) |
| **Runtime** | PowerShell 5.1+ (built into Windows) |
| **For Legacy boot** | CSM must be enabled in BIOS |

### Legacy Boot Notes

| Scenario | Legacy entries visible? |
|----------|----------------------|
| CSM enabled in BIOS | ✅ Yes |
| CSM disabled + Secure Boot ON | ❌ No |
| Pure BIOS system (no UEFI) | ❌ `bcdedit /enum firmware` unavailable |

> **To enable Legacy boot:** Enter BIOS → Disable Secure Boot → Enable CSM → Save & Reboot → Legacy entries will appear in Boot Switcher.

---

## 🔨 Building the EXE

The `Build-EXE.bat` script handles everything:

1. Self-elevates to Administrator
2. Installs the `ps2exe` PowerShell module (if not present)
3. Compiles `BootNextManager.ps1` → `BootNextManager.exe`
4. Flags: `-NoConsole` (GUI only) + `-RequireAdmin` (auto UAC)

```cmd
:: Manual build command
powershell -Command "Install-Module ps2exe -Force; Invoke-ps2exe -InputFile BootNextManager.ps1 -OutputFile BootNextManager.exe -NoConsole -RequireAdmin"
```

The resulting `.exe` is fully portable — copy to any Windows machine and run.

---

## 📁 Project Structure

```
boot-switcher/
├── BootNextManager.ps1    # Main application (PowerShell + WPF)
├── Build-EXE.bat          # Compile to standalone EXE
├── LICENSE                 # MIT License
└── README.md              # This file
```

---

## 🤝 Contributing

1. Fork the repo
2. Create a feature branch (`git checkout -b feature/awesome`)
3. Commit changes (`git commit -m 'Add awesome feature'`)
4. Push (`git push origin feature/awesome`)
5. Open a Pull Request

---

## 📄 License

MIT License — see [LICENSE](LICENSE) for details.

---

## ⭐ Star this repo if it saved you from BIOS menu hell!
