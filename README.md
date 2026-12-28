<div align="center">

<img src="screenshots/banner.png" alt="Windows Update Switch: a small menu that turns Windows 10 updates off and back on" width="100%">

# Windows Update Switch: Turn Off Windows 10 Updates

**A free, open-source script for Windows 10, in a single file.**
Press 1 to turn updates off and get back the space they use. Press 2 to put everything back.

[![Platform](https://img.shields.io/badge/platform-Windows%2010-0078D6)](#-requirements)
[![Made with](https://img.shields.io/badge/made%20with-Batch%20%2B%20PowerShell-5391FE)](Windows-Update-Switch.bat)
[![Dependencies](https://img.shields.io/badge/dependencies-none-22c55e)](#-quick-start)
[![License: MIT](https://img.shields.io/badge/license-MIT-6366f1)](LICENSE)
[![Stars](https://img.shields.io/github/stars/manishter/windows-update-switch?style=flat&color=f59e0b)](https://github.com/manishter/windows-update-switch/stargazers)

[Features](#-features) · [Screenshots](#-screenshots) · [Quick start](#-quick-start) · [Before you start](#%EF%B8%8F-before-you-turn-updates-off) · [What it changes](#-what-it-changes) · [FAQ](#-faq)

</div>

---

## 🚀 Why Windows Update Switch?

On an older PC or a small drive, Windows 10 updates can slow everything down and fill the disk.

Settings lets you pause updates for up to 35 days at a time. If that is enough for you, use it. Turning the Windows Update service off by hand often doesn't last, because Windows has a second service that repairs it.

**Windows Update Switch** turns off both, clears what updates left behind, and remembers your old settings so you can undo it with one key.

## ✨ Features

| | Feature | What it does |
|---|---|---|
| 🔌 | **Stays off** | Turns off Windows Update and the services and scheduled tasks that would start it again |
| 💾 | **Frees space** | Deletes leftover update downloads and releases the storage Windows keeps aside for updates, about 7 GB on many PCs |
| ↩️ | **One-key undo** | Saves your old settings first. Press 2 and they go back |
| 🛡️ | **Antivirus keeps updating** | Sets Microsoft Defender to get its virus updates straight from Microsoft instead of through Windows Update |
| ✅ | **Checks itself** | Reads the settings back at the end and says DONE or NOT FINISHED |
| 👀 | **Shows where you are** | The menu shows whether updates are on or off, and how much free space you have |
| 📄 | **One file** | Uses the Batch and PowerShell already in Windows. Nothing to install, and nothing keeps running in the background |

## 📸 Screenshots

<div align="center">

**The menu**
<img src="screenshots/menu-on.png" alt="Windows Update Switch menu showing that updates are on, the free space, and four options: turn off, turn on, restart, exit" width="760">

<br><br>

**After pressing 1: updates off and space freed**
<img src="screenshots/turned-off.png" alt="Windows Update Switch after turning updates off: DONE, Windows Update is OFF, with free space before and after" width="760">

<br><br>

| Updates are off | After pressing 2: back on |
|:---:|:---:|
| <img src="screenshots/menu-off.png" alt="Menu showing updates are off and a reminder to restart the PC" width="440"> | <img src="screenshots/turned-on.png" alt="Windows Update Switch after turning updates back on" width="440"> |

<sub>These show the script's real output from a test setup. How much space you get back depends on your PC.</sub>

</div>

## ⚡ Quick start

1. Open [`Windows-Update-Switch.bat`](Windows-Update-Switch.bat) and press the **Download raw file** button.
2. Double-click the file. If Windows warns about an unknown file, choose **More info**, then **Run anyway**. Click **Yes** when it asks for permission.
3. Press **1** to turn updates off.
4. Save your work, then press **3** to restart. The change needs one restart.

| Key | What it does |
|---|---|
| `1` | Turn updates off and free up space |
| `2` | Turn updates back on |
| `3` | Restart the PC straight away |
| `4` | Exit |

## ⚠️ Before you turn updates off

- **You stop getting security fixes.** Windows 10 PCs enrolled in Microsoft's [Extended Security Updates](https://www.microsoft.com/windows/extended-security-updates) can get them until 12 October 2027. It is safer to press `2` every month or two, install the updates, then press `1` again.
- **The Microsoft Store may stop installing and updating apps** while updates are off.
- **Don't use it on a work or school PC** that someone else looks after. Ask them first.

## 🔧 What it changes

| Part of Windows | Change |
|---|---|
| Services | `wuauserv`, `UsoSvc`, `WaaSMedicSvc` and `uhssvc` are set to Disabled |
| Scheduled tasks | Tasks in the `WindowsUpdate`, `UpdateOrchestrator` and `WaaSMedic` folders are switched off |
| Policy | `NoAutoUpdate` is set to 1, and updates are paused until 31 December 2099 |
| Microsoft Defender | Virus updates come from Microsoft directly first (`SignatureFallbackOrder`) |
| Files | `C:\Windows\SoftwareDistribution\Download` and the Delivery Optimization cache are emptied |
| Reserved storage | Switched off, if your PC uses it |

Your old service and task settings are saved in the registry under `HKLM\SOFTWARE\WindowsUpdateSwitch`. Option 2 puts them back and removes the rest. The deleted downloads don't come back, because Windows downloads what it needs again.

## 🧰 Requirements

- Windows 10, and an account that can approve administrator prompts
- Nothing to install. Releasing the reserved storage needs version 2004 or newer, and older versions skip that step

## 🔒 Privacy

The script has no network code and collects nothing. It is plain text, so you can open it in Notepad and read it before you run it.

## 🧠 How it works

```
Windows-Update-Switch.bat
 ├─ Batch       → asks for administrator permission and starts PowerShell
 ├─ PowerShell  → the menu, the settings, the clean-up and the final check
 └─ SYSTEM task → runs once for the parts Windows protects, then deletes itself
```

## 🧪 How it was tested

Every option, the undo and the error messages were run in an emulated Windows setup, with stand-ins for the update services. It has not been checked on every version of Windows 10, which is why it reads its own result back. If you see **NOT FINISHED**, restart and try again, then [open an issue](https://github.com/manishter/windows-update-switch/issues).

## ❓ FAQ

<details>
<summary><b>How do I turn off Windows 10 updates permanently?</b></summary>

Download <code>Windows-Update-Switch.bat</code>, double-click it, press <b>1</b>, then press <b>3</b> to restart. It is made to stay off after restarts, until you press <b>2</b>.
</details>

<details>
<summary><b>How do I turn Windows updates back on?</b></summary>

Open the same file, press <b>2</b>, then press <b>3</b> to restart. After that, open Settings, Update & Security, Windows Update and click <b>Check for updates</b>.
</details>

<details>
<summary><b>Can updates come back on their own?</b></summary>

Repairing or reinstalling Windows resets these settings. Open the file to see whether updates are on or off, and press <b>1</b> again if you need to.
</details>

<details>
<summary><b>Is it safe to turn off Windows updates?</b></summary>

The script saves your settings and can undo them. The risk is a PC without security fixes: new holes in Windows stay open until you update. Turn updates on now and then to catch up.
</details>

<details>
<summary><b>Why does Windows warn me about the file?</b></summary>

Windows shows that warning for scripts from the internet that are not signed. Open the file in Notepad to read what it does first.
</details>

<details>
<summary><b>Does it work on Windows 11?</b></summary>

It is made for Windows 10 and has not been tested on Windows 11.
</details>

## 👤 Author

**Manish Ter**: digital marketer with a technical background, building tools for real problems.

[![Website](https://img.shields.io/badge/website-manishter.com.np-3b82f6)](https://manishter.com.np)
[![LinkedIn](https://img.shields.io/badge/LinkedIn-manishter-0A66C2?logo=linkedin&logoColor=white)](https://www.linkedin.com/in/manishter)
[![GitHub](https://img.shields.io/badge/GitHub-manishter-181717?logo=github)](https://github.com/manishter)

Read [how Windows Update Switch was built](https://manishter.com.np/projects/windows-update-switch/), or [open an issue](https://github.com/manishter/windows-update-switch/issues) if you find a bug. If the script is useful to you, a ⭐ helps other people find it.

## 📄 License

Released under the [MIT License](LICENSE).

Independent project, not affiliated with or endorsed by Microsoft. Windows and Microsoft Defender belong to Microsoft.
