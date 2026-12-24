# What the two test machines look like

Read on December 24, 2026 with a check that changed nothing. Use these facts before guessing.

| | `server` | `win11` |
| --- | --- | --- |
| Windows | Server 2025, build 26100, AMD64 | Windows 11 Enterprise 25H2, build 26200, ARM64 |
| User | `runneradmin`, administrator, session 2, `explorer.exe` runs there too | Same |
| System Restore | Not supported at all | Present, no points yet |
| WinGet | On the path, 1.11 | **Not on the path**, although `Microsoft.DesktopAppInstaller` is installed for all users. It must be registered for the user or called from its folder |
| Edge | Stable, `Program Files (x86)\Microsoft\Edge\Application\<version>\Installer\setup.exe`. Uninstall entry is an MSI | Same |
| WebView2 | Present | Present |
| Chrome | Installed | Installed |
| Brave | Not installed | Not installed |
| OneDrive | No setup program | `System32\OneDriveSetup.exe` exists, OneDrive itself is not installed |
| Copilot app | No | No |
| Debloat apps | Almost none | Clipchamp, BingNews, BingSearch, BingWeather, MicrosoftOfficeHub, Solitaire, StartExperiencesApp, WidgetsPlatformRuntime, WebExperience, Todos, FeedbackHub, DevHome, QuickAssist, MSTeams, Sticky Notes, Outlook, YourPhone and more |
| DiagTrack | Disabled at the start | Disabled at the start |
| BITS, UsoSvc, wuauserv | Automatic, Automatic, Manual | Same |
| Network adapters | Virtual, no `*EEE` property | Same |
| Windows animations | Off | On |
| Fonts | Segoe UI Variable is there | Same |
| Defender live protection | Off | On |

## Installs

WinGet found all eight apps, plus `Microsoft.Edge` and `Microsoft.OneDrive`. Searching the Store for Copilot by name does not find Microsoft's Copilot app, so an exact Store ID is needed.

## Update tasks Windows keeps off by itself

Turning updates back on must not switch these on, or the PC ends up different from a normal one: `WakeUpAndContinueUpdates`, `WakeUpAndScanForUpdates`, `Schedule Wake To Work`, `Schedule Maintenance Work`. `Schedule Work` and `Scheduled Start` were off too; Windows turns those on and off by itself.

The Appraiser task is now called `Microsoft Compatibility Appraiser Exp` on 25H2.
