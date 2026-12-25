# Build reference

> Reference copy. The exact method for every change. `config/*.json` holds the same values in a form the app can load. Where it differs from `docs/DECISIONS.md`, DECISIONS wins.

These are the exact methods for Claude Code to build from. Each one was checked against Microsoft’s documentation, several independent guides, or the code of WinUtil and Win11Debloat, which are both MIT licensed.

Do not copy code from Atlas OS (GPL-3.0) or Winhance (PolyForm Shield, which bars competing products).

## Settings the app changes

The app saves nothing, so each tweak carries its own Windows default. “Delete” means removing the entry, which returns control to Windows.

| Tweak | Where | Set to | Windows default |
| --- | --- | --- | --- |
| Game Mode on | `HKCU\Software\Microsoft\GameBar` | `AllowAutoGameMode`=1, `AutoGameModeEnabled`=1 | Same (on) |
| GPU scheduling on | `HKLM\SYSTEM\CurrentControlSet\Control\GraphicsDrivers` | `HwSchMode`=2, restart | Delete |
| Windowed-game optimizations on | `HKCU\Software\Microsoft\DirectX\UserGpuPreferences` | `SwapEffectUpgradeEnable=1;` inside `DirectXUserGlobalSettings`. Keep the rest of the text. | `SwapEffectUpgradeEnable=0;` |
| Background recording off | `HKCU\Software\Microsoft\Windows\CurrentVersion\GameDVR` | `HistoricalCaptureEnabled`=0. Not `AppCaptureEnabled`: that turns off every Game Bar recording | Delete (off) |
| Mouse acceleration off | `HKCU\Control Panel\Mouse` | `MouseSpeed`, `MouseThreshold1`, `MouseThreshold2` = 0 | 1, 6, 10 |
| Multiplane overlay off | `HKLM\SOFTWARE\Microsoft\Windows\Dwm` | `OverlayTestMode`=5 | Delete |
| Multiplane overlay fully off | `HKLM\SYSTEM\CurrentControlSet\Control\GraphicsDrivers` | Also `DisableOverlays`=1 | Delete |
| Delay feature updates (Pro) | `HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate` | `DeferFeatureUpdates`=1, `DeferFeatureUpdatesPeriodInDays`=365 | Delete |
| Delay security updates (Pro) | Same place | `DeferQualityUpdates`=1, `DeferQualityUpdatesPeriodInDays`=4 | Delete |
| Stop Windows replacing drivers (Pro) | Same place | `ExcludeWUDriversInQualityUpdate`=1 | Delete |
| Stop sharing updates with other PCs | `HKLM\SOFTWARE\Policies\Microsoft\Windows\DeliveryOptimization` | `DODownloadMode`=0 | Delete |
| Recall and Click to Do off (listed for Pro) | `HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsAI` | `AllowRecallEnablement`=0, `DisableAIDataAnalysis`=1, `DisableClickToDo`=1 | Delete |
| Memory Integrity off (Custom, warning) | `HKLM\SYSTEM\CurrentControlSet\Control\DeviceGuard\Scenarios\HypervisorEnforcedCodeIntegrity` | `Enabled`=0, restart. Left alone where the entry is missing | 1 |

### Ads, suggestions and tracking off

| Group | Where | Set to 0 unless noted. Windows default: delete, except where shown |
| --- | --- | --- |
| Suggested and auto-installed apps | `HKCU\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager` | `SilentInstalledAppsEnabled`, `PreInstalledAppsEnabled`, `OemPreInstalledAppsEnabled`, `SystemPaneSuggestionsEnabled`, `SoftLandingEnabled`, and `SubscribedContent-` 310093, 338387, 338388, 338389, 338393, 353694, 353696 and 353698 (each ending in `Enabled`). Default: 1 |
| Promoted apps, all users | `HKLM\SOFTWARE\Policies\Microsoft\Windows\CloudContent` | `DisableWindowsConsumerFeatures`=1 |
| Start menu suggestions | `HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced` | `Start_IrisRecommendations`, `ShowSyncProviderNotifications`, `Start_AccountNotifications`. Default: 1 |
| “Finish setting up” screen | `HKCU\Software\Microsoft\Windows\CurrentVersion\UserProfileEngagement` | `ScoobeSystemSettingEnabled` |
| Web results in search | `HKCU\Software\Policies\Microsoft\Windows\Explorer` | `DisableSearchBoxSuggestions`=1 |
| Advertising ID | `HKCU\Software\Microsoft\Windows\CurrentVersion\AdvertisingInfo` | `Enabled`. Default: 1 |
| Tailored experiences | `HKCU\Software\Microsoft\Windows\CurrentVersion\Privacy` | `TailoredExperiencesWithDiagnosticDataEnabled`. Default: 1 |
| Usage data | `HKLM\SOFTWARE\Policies\Microsoft\Windows\DataCollection` | `AllowTelemetry`, plus `DoNotShowFeedbackNotifications`=1. Home and Pro still send the required minimum. |
| Activity history | `HKLM\SOFTWARE\Policies\Microsoft\Windows\System` | `PublishUserActivities`, `UploadUserActivities` |
| Usage data service | Service `DiagTrack` | Stop and disable. Default: Automatic |
| Usage data tasks | Task Scheduler, under `\Microsoft\Windows\` | Disable `Microsoft Compatibility Appraiser`, `ProgramDataUpdater`, `Consolidator` and `UsbCeip`. Default: enabled |

### Extra help for slow PCs

These make Windows feel quicker. None has a proven FPS gain, so they sit in Custom.

| Tweak | Where | Set to | Windows default |
| --- | --- | --- | --- |
| Start programs sooner after sign-in | `HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Serialize` | `Startupdelayinmsec`=0, `WaitForIdleState`=0 | Delete |
| Transparency off | `HKCU\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize` | `EnableTransparency`=0 | 1 |
| Store apps off in the background | `HKCU\Software\Microsoft\Windows\CurrentVersion\BackgroundAccessApplications` | `GlobalUserDisabled`=1. Warn: stops Phone Link and calendar alerts | 0 |
| Full shutdown (Fast Startup off) | `HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\Power` | `HiberbootEnabled`=0. Slower start, cleaner reset | 1 |
| Windows animations | Windows visual effects page | Open it for the user | Not needed |

**Restore point:** run `Enable-ComputerRestore` on the Windows drive, then `Checkpoint-Computer`. Windows allows one point per 24 hours unless `SystemRestorePointCreationFrequency`=0 in `HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore`. Confirm the point exists before changing anything.

## Windows 10 and Windows 11

The app runs on Windows 11 and on Windows 10 from build 19041 (version 2004). An entry in `config/*.json` with `"windows": 10` or `"windows": 11` is shown and run only there. `Get-EuData` leaves the others out, so every screen gets the right list.

| Only on | What | Why |
| --- | --- | --- |
| 11 | Windowed-game boost, Recall, Widgets | [Windows 10 does not have them](https://support.microsoft.com/en-us/windows/optimizations-for-windowed-games-in-windows-11-3f006843-2c7e-4ed0-9a5e-f9389e535952) |
| 11 | Memory Integrity off | Windows 10 leaves it off by itself, so "Windows default" would turn on something that was never on |
| 11 | `DiagTrack` in "Usage data off" | See below |
| 11 | Paint and Notepad in the Debloat list | On Windows 10 they are not Store apps |
| 10 | Taskbar news off: `HKLM\SOFTWARE\Policies\Microsoft\Windows\Windows Feeds`, `EnableFeeds`=0, and `HKCU\Software\Microsoft\Windows\CurrentVersion\Policies\Explorer`, `HideSCAMeetNow`=1. Default: delete both | [Microsoft, news and interests](https://learn.microsoft.com/en-gb/windows/privacy/manage-connections-from-windows-operating-system-components-to-microsoft-services). Microsoft lists the first one for Pro, not Home |
| 11 | "Delay big updates" | Windows 10 gets no more feature updates. A PC with such a policy [does not move from 10 to 11 by itself](https://learn.microsoft.com/en-us/windows/whats-new/windows-11-prepare), so there it could only keep Windows 11 away |
| 10 | `AllowTelemetry`=1 instead of 0 in "Usage data off" | On Home and Pro both mean the required minimum. People report that 0 gets in the way of the sign-up below |
| 10 | Cortana (ticked) | It stopped working in 2023 |
| 10 | Movies & TV (not ticked) | It is the normal video player of Windows 10 |
| 10 | Mixed Reality Portal (not ticked, with a warning) | Windows VR headsets need it, and [home users can't download it since November 1, 2026](https://www.theregister.com/2023/12/27/windows_mixed_reality_is_dead/) |
| 10 | Paint 3D, 3D Viewer, Mail, Calendar, People, OneNote for Windows 10 (not ticked, with a warning) | [They can't be installed again](https://learn.microsoft.com/en-us/Windows/Whats-New/deprecated-features), or can hold things that are saved nowhere else |
| 10 | "Security updates" on Start, "Move to Windows 11" in Guides, "Free update sign-up" in Fix-it | Below |

**Free security updates.** Consumer ESU gives Windows 10 22H2 [security updates until October 12, 2027](https://www.microsoft.com/en-us/windows/extended-security-updates). People sign up in Windows Update with "Enroll now". It is free with a backup of the settings, and otherwise 1,000 Rewards points or 30 dollars.

**Why `DiagTrack` stays on.** Windows seems to need this service to find out that a PC may sign up. This comes from [answers on Microsoft's forum](https://learn.microsoft.com/en-nz/answers/questions/5585192/no-windows-update-option-visible-still-for-windows) and [several guides](https://www.windowsdigitals.com/kb5126256-installed-cant-enroll-windows-10-esu), not from Microsoft's own documentation. Turning it off is not worth the risk that someone gets no security updates.

**"Free update sign-up"** sets `DiagTrack` to Automatic (the Windows default), starts it, and runs `ClipESUConsumer.exe -evaluateEligibility`, Windows' own check. Any other exit code than 0 counts as failed. If that file is missing, updates are missing, and nothing is changed. The hidden switch that some guides add under `FeatureManagement\Overrides` is left out: Microsoft does not document it.

**Left out:** a policy that keeps a PC on Windows 10 (`TargetReleaseVersion`). Microsoft says it [stops working 60 days after a version is no longer supported](https://learn.microsoft.com/en-us/windows/deployment/update/waas-wufb-group-policy), and that day has passed.

**After moving to Windows 11**, "Taskbar news off" is no longer in the list. Its two values stay behind and Windows 11 has no use for them. "Usage data off" can be undone on both.

## Rules for every PC

- No hardware, file, program or settings scanning, and nothing is sent off the PC
- Save nothing on the PC, including logs and undo files
- Make and verify a restore point before the first change of each session. If it fails, ask before going on
- Give each tweak its own entry: apply, Windows default, label, warning and proof link
- Use labels such as “Nvidia only”, “Desktop only” and “Windows Pro only” instead of detection
- Never remove Game Bar, and never change the power plan or core parking
- Leave Windows services at their defaults, except `DiagTrack` and the Windows Update off switch
- If Windows blocks the script, explain why and stop before changing anything

## The three tweaks that were "check first"

Confirmed on December 24, 2026. No test shows that any of them helps, so all three stay in Custom, marked "Unproven".

| Tweak | Confirmed | Source |
| --- | --- | --- |
| USB power saving off | Group `2a737441-1930-4402-8d77-b2bebba308a3`, setting `48e6b7a6-50f5-4782-a5d4-53bb8f07e226`. 0 is off, 1 is on, and Windows starts with 1. Microsoft recommends leaving it on | [Microsoft, USB selective suspend](https://learn.microsoft.com/en-us/windows-hardware/drivers/usbcon/usb-selective-suspend), and the same command in [Microsoft’s Teams Rooms help](https://learn.microsoft.com/en-us/troubleshoot/microsoftteams/teams-rooms-and-devices/usb-selective-suspend-status-unhealthy) |
| Network adapter tweaks | Keyword `*EEE`, 0 is off. `Reset-NetAdapterAdvancedProperty` accepts only `-DisplayName`, and works for one property | [Microsoft, power management keywords](https://learn.microsoft.com/en-us/windows-hardware/drivers/network/standardized-inf-keywords-for-power-management), [Reset-NetAdapterAdvancedProperty](https://learn.microsoft.com/en-us/powershell/module/netadapter/reset-netadapteradvancedproperty) |
| Custom DNS | `1.1.1.1`, `1.0.0.1`, `2606:4700:4700::1111`, `2606:4700:4700::1001`. `-ResetServerAddresses` goes back to automatic | [Cloudflare, IP addresses](https://developers.cloudflare.com/1.1.1.1/ip-addresses), [Set-DnsClientServerAddress](https://learn.microsoft.com/en-us/powershell/module/dnsclient/set-dnsclientserveraddress) |

## Never touch

- Defender, the firewall and Security Center
- Windows Update, BITS and Delivery Optimization services, except through the Custom off switch
- Edge WebView2, which many launchers use to draw their windows
- Microsoft Store, Gaming Services, Xbox sign-in, save and controller services
- Bluetooth and audio services
- Anti-cheat services and the page file

## Removing Edge, OneDrive and Copilot

Order matters, so each removal runs these steps in turn.

**Edge**

1. Install Chrome or Brave and confirm its program file is there.
2. Unlock Edge’s uninstaller. WinUtil and Win11Debloat both create an empty `MicrosoftEdge.exe` in the old Edge folder. Win11Debloat also adds an `AllowUninstall` entry under `HKLM\SOFTWARE\Microsoft\EdgeUpdateDev`.
3. Run Edge’s own `setup.exe` with `--uninstall --system-level --force-uninstall`. Leave out `--delete-profile`, so bookmarks and passwords stay.
4. Remove leftover Edge shortcuts and the temporary files from step 2.
5. Check that WebView2 is still there, and reinstall it if not.

Microsoft’s settings that block Edge installs apply only to [PCs joined to a company domain](https://learn.microsoft.com/en-us/deployedge/microsoft-edge-update-policies). Do not promise that Edge stays gone.

**OneDrive**

1. When Review opens with OneDrive picked, look whether its folder on this PC holds any file. If it is empty, say that nothing is lost. If it has files, say so and offer two choices: **Move them for me**, or **I'll do it first**, which leaves OneDrive alone for now.
2. Ask OneDrive to download files that are only online. If that does not work, stop and name one. No file is moved. Files that did arrive stay on the PC.
3. Copy Desktop, Documents, Pictures, Music, Videos and Downloads to the normal folders, and everything else to `Documents\From OneDrive`. Compare every copy with its original. If one fails, or if a folder on either side is a link to another place, stop and delete nothing. Also stop when the OneDrive folder is on a drive that cannot be opened.
4. Point those folders back to the user’s own profile folder.
5. Block deletion on the OneDrive folder, run OneDrive’s own uninstaller, then lift the block.
6. Only when OneDrive is gone, so nothing is deleted online: delete each original whose copy is exactly the same, then the empty folders. Anything else stays, and Finished says where.
7. Delete what its uninstaller leaves for this person: `HKCU\Software\Microsoft\OneDrive`, the start entries `OneDrive` and `OneDriveSetup` (that one would install it again), the variables that point to it, its two scheduled tasks, and its program folders. `ProgramData\Microsoft OneDrive` stays while another person on the PC still has OneDrive. A program file that Windows has open stays until a restart, and Finished says which folder to delete.

**Copilot**

1. Remove the Copilot app for all users.

Fix-it reinstalls each one through WinGet: `Microsoft.Edge`, `Microsoft.OneDrive`, and Copilot from the Microsoft Store.

## Debloat list

The list is the same on every PC. If an app is not installed, the app skips it silently. Remove each one for all users, and from new accounts too.

| Ticked at the start | Package name |
| --- | --- |
| Edge, OneDrive, Copilot | See above; Copilot is `Microsoft.Copilot` |
| Clipchamp | `Clipchamp.Clipchamp` |
| News, Weather, Bing search | `Microsoft.BingNews`, `Microsoft.BingWeather`, `Microsoft.BingSearch` |
| Microsoft 365 ads app | `Microsoft.MicrosoftOfficeHub` |
| Solitaire | `Microsoft.MicrosoftSolitaireCollection` |
| Widgets | `MicrosoftWindows.Client.WebExperience`, `Microsoft.WidgetsPlatformRuntime`, `Microsoft.StartExperiencesApp` |
| Teams (personal) | `MSTeams`, `MicrosoftTeams` |
| To Do, Journal, Power Automate | `Microsoft.Todos`, `Microsoft.MicrosoftJournal`, `Microsoft.PowerAutomateDesktop` |
| Feedback Hub, Tips, Dev Home | `Microsoft.WindowsFeedbackHub`, `Microsoft.Getstarted`, `Microsoft.Windows.DevHome` |
| Family, Quick Assist | `MicrosoftCorporationII.MicrosoftFamily`, `MicrosoftCorporationII.QuickAssist` |
| Maps, Movies & TV, Skype | `Microsoft.WindowsMaps`, `Microsoft.ZuneVideo`, `Microsoft.SkypeApp` |
| Promoted games and LinkedIn | Candy Crush, Bubble Witch, March of Empires, LinkedIn |

**Listed but not ticked:** Outlook, Phone Link, Sticky Notes, Alarms, Sound Recorder, Camera, Photos, Paint, Snipping Tool, Media Player, Calculator, Notepad and the Xbox app. Sticky Notes can hold someone’s notes, so it carries a warning.

**Also not ticked:** Spotify, WhatsApp and Netflix, since people on used PCs may have installed them. The same goes for PC maker apps from HP, Dell, Lenovo, MSI and others, which may control fans or keyboards.

**Never listed:** Microsoft Store, WinGet, Windows Terminal, Get Help, Game Bar, Xbox sign-in, Gaming Services and WebView2.

## Windows Update off switch

Steps 1 to 4 match how WinUtil does it. "Windows Update, Turn on" in Fix-it and the Windows default in Custom reverse every step.

1. Show the warning: no security fixes and no Microsoft Store downloads until updates are turned back on.
2. In `HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU`, set `NoAutoUpdate`=1 and `AUOptions`=1.
3. Stop and disable the services `wuauserv`, `UsoSvc` and `BITS`.
4. Turn off the scheduled tasks for Windows Update, Update Orchestrator, Update Assistant and WaaSMedic.
5. Lock `wuauserv`, `UsoSvc`, `BITS` and `WaaSMedicSvc` with Windows Update Blocker, `/D /P`.
6. Ask for a restart.

**Why the lock:** other programs can switch `BITS` and `wuauserv` back on. The test machines showed this within minutes, also with the update repair service (`WaaSMedicSvc`) off. With the lock nobody can change these services, not even Windows, because their registry keys are read-only.

**The tool:** Windows Update Blocker 1.8 by Sordum, 64-bit, SHA256 `187EEEE9E518011DE1B87CFB0ED03E12EA551E9011F0C8DEFDD0E4535E672DA2`. Any other file is refused. A new version needs a new test first. It runs from a folder only administrators can write to, and that folder is deleted right after.

**Only its lock is used.** With its own settings the tool also points Windows to an update server that does not exist, blocks the Store's and Windows' own download programs, changes how `wuauserv` starts, and loosens the rights of `TrustedInstaller`. `Get-EuBlockerSetting` turns all of that off.

**Microsoft Defender still gets its updates.** On both test machines it fetched new virus definitions and a new version of itself from Microsoft's own download page while Windows Update was locked. A slow test checks this.

**The way back** is our own code and needs no download. For each locked service it gives the registry key its normal rights and owner again, removes the mark `WubLock`, and then runs steps 4 to 2 backwards. If someone used the tool without this app, with its own settings, the app takes the lock off too but says that the rest has to be undone in the tool itself.

## Cleanup and Fix-it

| Action | How |
| --- | --- |
| Temp files | Clear the user and Windows temp folders, skipping files in use |
| Leftover system files | Windows Error Reporting folders, crash files (`*.dmp`) and `Delete-DeliveryOptimizationCache`. Disk Cleanup itself is not used: it finishes but [stays open until the mouse moves](https://learn.microsoft.com/en-us/answers/questions/2197296/disk-cleanup-(cleanmgr)-wont-close-at-end-until-th) |
| Old Windows files | `Dism /Online /Cleanup-Image /StartComponentCleanup`. Leave out `/ResetBase`, which stops people uninstalling updates |
| Repair Windows files | `Dism /Online /Cleanup-Image /RestoreHealth`, then `sfc /scannow` |
| Reset the network | Reset Winsock and TCP/IP, then clear the DNS cache. Warn that custom network settings are lost |
| Reset Windows Update | Restart its services and clear its download folder |
| Repair app installs | Reinstall WinGet |
| Fix screen flicker | Turn off multiplane overlay: `HKLM\SOFTWARE\Microsoft\Windows\Dwm`, `OverlayTestMode`=5. Undo deletes it |
| Virus scan | Start a Microsoft Defender quick scan |
| Startup programs and unused apps | Open the matching Windows Settings page |

## Install list

| App | WinGet ID |
| --- | --- |
| Steam | `Valve.Steam` |
| Epic Games | `EpicGames.EpicGamesLauncher` |
| Battle.net | `Blizzard.BattleNet` |
| EA app | `ElectronicArts.EADesktop` |
| Ubisoft Connect | `Ubisoft.Connect` |
| Chrome | `Google.Chrome` |
| Brave | `Brave.Brave` |
| Discord | Discord.Discord |

Settings inside Steam and most launchers have no official outside switch. Only browser settings are officially documented, so launcher changes start as guided steps.

## How the app is put together

- **Launch:** one PowerShell command downloads the latest version, asks for administrator rights, and opens the window
- **Language:** PowerShell 5.1 with a Windows (WPF) window, since both come with Windows 11
- **Tweaks:** one JSON file, one entry per tweak, separate from the code
- **Parts:** separate files for each tab, joined into a single script by a build step
- **License:** MIT, with WinUtil and Win11Debloat credited for anything reused

## What the cloud tests must prove

These run by themselves on every change.

- [ ] The script builds, opens its window and closes cleanly
- [ ] Every tweak applies, and its Windows default puts the normal value back
- [ ] Every tweak has a label, a proof link and a Windows default
- [ ] A failed restore point stops and asks
- [ ] Debloat skips apps that are not installed
- [ ] Installs work with Windows Update both on and off
- [ ] Turning updates off and on returns every service and task to normal
- [ ] Nothing is left on the PC after the app closes, apart from the changes themselves

Cloud machines cannot sign in to OneDrive, so files that are only online cannot be tested there. It ships with the most cautious steps, and it stops rather than guesses.
