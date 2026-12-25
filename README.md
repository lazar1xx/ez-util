# EZ Util

A free, open source app that cleans up a Windows 10 or 11 PC and gets it ready for gaming. Settings and app removals are shown to you before they happen, and a restore point comes first.

![The Optimize tab](docs/pictures/optimize.png)

> **Preview.** EZ Util was tested on GitHub's Windows machines, not yet on many real PCs. Read [What is not tested](#what-is-not-tested) first.

## Start it

1. Right-click the Start button and pick **Terminal (Admin)** or **Windows PowerShell (Admin)**.
2. Paste this line and press Enter:

```powershell
irm https://github.com/lazar1xx/ez-util/releases/download/v0.1.2-preview/ez-util.ps1 | iex
```

A window opens. The black PowerShell window stays open behind it. Leave that one alone until you are done.

This line works once the preview is on the [releases page](https://github.com/lazar1xx/ez-util/releases). There is nothing to install, and nothing stays on your PC when you close it.

## What it does

| Tab | What it is for |
| --- | --- |
| Start | Things to check on your PC first, such as your screen's refresh rate |
| Optimize | Settings for games, privacy, updates and slow PCs. Pick Safe, Gaming or Custom |
| Debloat | Removes apps you don't use. You choose which |
| Cleanup | Clears temp files, the Recycle Bin and old update files |
| Apps | Installs Steam, Discord, Chrome and other favorites |
| Fix-it | Repairs Windows, updates, the network and app installs, and puts things back |
| Myths | Tweaks that do nothing or cause harm |
| Guides | Short help for the things only you can do |

EZ Util does not promise more FPS. Where there is a published test, the app shows the result. Tweaks without a good test are marked "Unproven", and nothing picks them for you.

## Windows 10

EZ Util works on Windows 10 from version 2004 on. It shows only what fits your version of Windows, so the lists are a little different from Windows 11.

![The Start tab on Windows 10](docs/pictures/windows10.png)

- **Security updates are still free.** Windows 10 stopped getting normal updates in October 2025, but Microsoft gives home users [security updates until October 12, 2027](https://www.microsoft.com/en-us/windows/extended-security-updates). You have to sign up with a Microsoft account. **Security updates** on the Start tab shows how.
- **No "Enroll now" in Windows Update?** Use **Free update sign-up** in Fix-it. It turns a Windows service back on that this sign-up seems to need, and lets Windows check your PC again. EZ Util itself leaves that service on.
- **Extra cleaning for Windows 10:** Cortana.
- **The news on the taskbar** is a guide with two clicks, because Windows does not let apps turn it off.
- **Paint 3D, 3D Viewer and Mixed Reality Portal can't be installed again** once they are removed, because Microsoft no longer offers them. They are not ticked, and the Review screen warns you. Windows VR headsets, such as the HP Reverb, need Mixed Reality Portal.
- **Moving to Windows 11** is a guide in the app. EZ Util never upgrades your PC.

## What it changes

- **Only what you pick.** The Review screen lists every setting and every app to remove before it starts. Cleanup, Apps and Fix-it start right after you press their button.
- **Cleanup deletes for good.** The Recycle Bin is only emptied if you tick it.
- **A restore point comes first.** If Windows can't make one, the app stops and asks you.
- **Edge, OneDrive and Copilot are ticked on the Debloat tab.** Untick what you want to keep. Chrome or Brave goes in before Edge is removed.
- **OneDrive:** the app looks whether there are files in it and tells you. It can move them for you, or you move them first. Every file is copied to your normal folders and compared before the original is deleted. If one can't be copied, OneDrive stays and nothing is deleted. Your files at onedrive.com are not touched.
- **It never changes** Microsoft Defender's settings, the firewall, Secure Boot, TPM, anti-cheat or Game Bar, and it never removes the Microsoft Store.
- **Two choices in Custom make a PC less safe:** turning off Windows Update and turning off Memory Integrity. Nothing picks them for you, and both show a warning. Without Windows Update, Microsoft Store downloads stop too.
- **Windows Update off is locked with [Windows Update Blocker](https://www.sordum.org/9470/windows-update-blocker-v1-8/), a free tool by Sordum.** Without that lock, other programs can switch updates back on. The app downloads it from Sordum's website, runs only the exact version we tested, uses it once and deletes it. If the website does not give the file, updates are still turned off, and the last screen says the lock is missing. Turning updates back on needs no download. Microsoft Defender still gets its updates.
- **It does not scan your PC, send anything or save anything.** It only downloads what your picks need: the apps, the repair files and Windows Update Blocker.

The exact settings are in [docs/SETTINGS.md](docs/SETTINGS.md), and the sources behind them in [docs/RESEARCH.md](docs/RESEARCH.md).

![The Review screen](docs/pictures/review.png)

## How to go back

- **One setting:** open Optimize, then Custom, switch to **Windows default**, pick the setting and apply.
- **Edge, OneDrive, Copilot or Windows Update:** use **Put things back** in Fix-it.
- **Other apps:** install them again from the Microsoft Store. It no longer has a few old ones, such as Maps and Skype, which stopped working anyway. What you saved inside a removed app does not come back.
- **No internet:** EZ Util itself starts from the internet. Without it, search Windows for **Create a restore point**, open it and press **System Restore**.
- **All settings:** open **Restore points** in Fix-it and pick the one called EZ Util. A restore point does not move files. If OneDrive files were moved, Windows may look for Documents in the old OneDrive folder again, while your files stay in your normal folders.

## If Windows blocks it

- **This can happen, and it is normal for an app like this one.** If Windows or your antivirus stops only one step, that step is left out and the last screen says which.
- **Smart App Control** can block scripts that are not signed, and EZ Util is not signed yet. The app never turns this off. If it blocks EZ Util, EZ Util will not run on that PC for now.
- **Your antivirus** may warn you, because the app removes programs and changes settings. Every line of the script can be read, and nothing is hidden or encoded. If you are not sure, don't run it.
- **On a work or school PC**, ask whoever looks after it first.

## What is not tested

Every setting was turned on and back again on a real Windows 11 machine and a Windows Server machine, except the network adapter one. Removing and putting back Edge, OneDrive and Copilot, Cleanup, and the Fix-it repairs were run for real as well. These parts still need a real PC:

- **Windows 10 itself.** GitHub has no Windows 10 machine. The Windows 10 lists run on Windows Server 2022, which is close to it but not the same. The Windows 10 apps and the sign-up for free updates are not on that machine, so removing those apps and that repair are only tested with stand-ins. Edge was removed for real on that machine, but on a real Windows 10 PC Windows may refuse it. Then Edge stays, and the last screen says so.
- OneDrive with a signed-in account and files that are only online. The test machines have no account.
- The network adapter tweak. No test machine has the right adapter.
- Whether Windows Update stays off for days. With the lock it stayed fully off for as long as we watched, a little over eight minutes. Without the lock, another program sometimes switched two of its services back on within minutes.
- The buttons that only open one of Windows' own pages.
- What games gain. EZ Util shows published tests, not its own.
- PCs where someone else types the administrator password.
- Antivirus programs other than Microsoft Defender.

## Found a problem?

[Open an issue](https://github.com/lazar1xx/ez-util/issues) and say which button you pressed and what the last screen said.

## For developers

`build.ps1` joins `src/` and `config/` into one script, `dist/ez-util.ps1`. Tests run with `tests/run.ps1`. Start with [CLAUDE.md](CLAUDE.md) and [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md).

EZ Util is under the [MIT License](LICENSE). Work by others is listed in [THIRD-PARTY-NOTICES.md](THIRD-PARTY-NOTICES.md).
