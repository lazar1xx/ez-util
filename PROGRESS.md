# Progress

Active session: cse_01PAdN9b6Zxr3hvHfrnHR4kS, 2026-12-25 04:31 UTC

Update this file in the same commit as the work. Status is one of: to do, working, done, parked, not possible here.

## Now

Next task: none. Phase 10 (Windows 10) is built. The owner has the next steps in `docs/MORNING.md`. There is no pull request for it yet.

## Tasks

| # | Task | Status | How it was checked |
| --- | --- | --- | --- |
| 4.1 | Unpack, set up files, first Windows run | done | 27 files unpacked, both Windows machines say "all checks passed" |
| 4.2 | Build script | done | Both machines build it and parse it in PowerShell 5.1 |
| 4.3 | Engine: apply and Windows default | done | All seven action types go on and back on both machines, except the network adapter one: no test machine has such an adapter |
| 4.4 | Restore point | done | Stand-in tests for success, failure and "Windows skipped it". A real restore point was made on `win11` |
| 4.5 | Background job and progress | done | Tests with fake slow jobs on both machines |
| 4.6 | Window, tabs, dark and light | done | Pictures from both machines compared with the mockup |
| 4.7 | Screenshots of every screen | done | 40 pictures in `/tmp/ci/server/screens` and `/tmp/ci/win11/screens` |
| 4.8 | One tweak all the way through | done | The real window is clicked through on both machines: one tweak on and back, with a real restore point on `win11` |
| 5.1 | Confirm the three "check first" tweaks | done | All three confirmed from Microsoft and Cloudflare pages; sources in docs/SETTINGS.md |
| 5.2 | Optimize tab | done | Pictures of every mode on both machines compared with the mockup |
| 5.3 | Round trip for all tweaks | done | 21 of 22 tweaks go on and back on both machines. The network adapter tweak is not possible here: no test machine has such an adapter |
| 5.4 | Review, Working, Finished, no restore point | done | Tested through the real window on both machines, also "Stop here" and closing halfway |
| 5.5 | Debloat tab and app removal | done | Clipchamp and Solitaire removed for real on `win11`, also for new accounts |
| 5.6 | Edge removal | done | Edge removed and put back for real on `win11`. WebView2 and the Edge profile stay. Not run on `server` |
| 5.7 | OneDrive removal | done | Installed and removed for real on `win11`, with Documents inside it. Not tested: a signed-in account, no test machine has one |
| 5.8 | Copilot removal | done | Installed from the Store and removed for real on `win11` |
| 5.9 | Windows Update off and on | done | Off and on again on both machines. The update policy, scheduler and tasks stay off, but another program can switch two services back on. The app says so |
| 5.10 | Cleanup tab | done | Temp files, Recycle Bin, error reports and old update files are cleared for real. Files in use, new files and Downloads stay |
| 6.1 | Start tab | done | Text checked word for word against the data on both machines. Not tested: clicking the buttons that open Windows pages |
| 6.2 | Apps tab and installs | done | WinGet knows all eight apps, and 7-Zip installs for real, on both machines |
| 6.3 | Fix-it tab | done | Every repair and "put back" button ran for real. "Restore points" opens Windows' own window and was not clicked |
| 6.4 | Myths and Guides | done | Every link was opened. One was dead and has a new source. Intel and TechPowerUp block robots, so those two need a look by a person |
| 6.5 | Follow the Windows theme | done | Colors change with the theme on both machines |
| 6.6 | Motion | done | No motion on `server`, where Windows animations are off. Not tested: how the motion looks, since pictures stand still |
| 6.7 | Keyboard, screen readers, scaling | done | With only Tab and Space you can pick, review and apply on both machines. Nothing is cut off at 125%, 150% or on a small laptop |
| 6.8 | Nothing left behind | done | The app was used from start to finish on both machines. Only the picked setting was left |
| 7.1 | README | done | Written, with pictures from `win11`. The start command works only after the owner makes the release |
| 7.2 | License and credits | done | Icons from Feather and Lucide and the heading font are credited. The one file people get now ends with the license texts |
| 7.3 | Full safety review | done | One "Stop" and seven smaller points, all fixed. The reviewer checked again: no "Stop" left |
| 7.4 | Full design review | done | All screens match the mockup. One large point, Review on small screens, was fixed and checked in new pictures |
| 7.5 | Improvement round | done | Improver looked at the pictures. The small idea (undo for the flicker fix) is built, three are in IDEAS.md |
| 7.6 | Morning report and draft pull request | done | `docs/MORNING.md`, and draft pull request 1 |
| 8.1 | Windows Update Blocker for "Windows Update off" | done | Off and on for real on both machines: the lock holds, a five-minute test found nothing switched back on, and going back restores every service and its rights exactly. Defender still updated itself meanwhile |
| 8.2 | OneDrive: say when files are in it, move them, then remove everything | done | For real on Windows 11: both test files moved and compared, and nothing of OneDrive is left: no files, tasks, settings or start entries |
| 8.3 | Fits small laptops up to big monitors | done | Pictures from a small laptop up to 4K on both machines, looked at by eye and by the design-reviewer |
| 8.4 | Say up front that Windows or an antivirus may block a step | done | On the Review screen, in the README and, when it happens, on the last screen. The error codes are tested. A real block is not tested |
| 8.5 | The name EZ Util everywhere | done | A search finds the old name only in the handoff and older documents. The branch keeps its name. New pictures and report are in `docs/` |
| 8.6 | Safety and design review of phase 8 | done | Three reviews. Two "Stop" findings, a link in OneDrive and an unlock that failed, are fixed and tested. Nothing is open |
| 9.1 | The new look and logo on every screen | done | All checks passed on both machines. All 89 pictures were made, from a small laptop up to 4K, and looked at next to the drawing. Not tested: the logo on a real taskbar |
| 9.2 | Design and safety review of phase 9 | done | No "Stop". Three "Fix soon" and some smaller points, all fixed and tested on both machines: "Continue anyway" and "Done" no longer stand where "Clean now" was |
| 9.3 | New README pictures, documents and a pull request for v0.1.1-preview | done | Pictures from `win11`. The start line in the README works once the owner publishes `v0.1.1-preview` |
| 9.4 | Old Windows update files: ask for a restart instead of showing a DISM number | done | Found by the owner on a laptop. All checks passed on both machines, with the real cleanup and the real repair. The message itself is tested with the same number faked, not with a real waiting update. Not in a release yet |
| 10.1 | Start on Windows 10, and give 10 and 11 each their own list of tweaks, apps and guides | done | All checks passed on all three machines, with pictures of every Windows 10 screen. Turning off the taskbar news was refused by a protection of Windows on `win11`, so that is a guide now. Not tested: a real Windows 10 PC, removing the Windows 10 apps, and whether Windows 10 lets Edge go |
| 10.2 | Help with the free security updates: "Security updates" on Start and "Free update sign-up" in Fix-it | done | Tested with stand-ins, and for real only that nothing changes where Windows has no check for it. Not tested: a real sign-up |
| 10.3 | A third test machine, `server22` (Windows Server 2022), the closest to Windows 10 that GitHub has | done | All parts passed, also the slow repairs, the update switch and removing Edge. Once a file `FailureReportMetadata_15372.txt` appeared in the temp folder of `win11`. It did not come back, so nobody knows which program made it. The test now writes down who owns such a file |
| 10.4 | README and documents for Windows 10 | done | The start line in the README works once the owner publishes `v0.1.2-preview` |
| 10.5 | Safety and design review of phase 10 | done | One "Stop": Mixed Reality Portal was ticked, and VR headsets need it. That and all smaller points are fixed. The lead looked at the pictures; the design has no new parts |

## Parked

- Windows Update Blocker through WinGet: WinGet refused it, because the file does not match its own list. Not overridden. The app takes the file from Sordum and checks it itself.
- Reading whether releases are locked: GitHub refused it for Claude. Only the owner can see and change that setting.

## Refused by a rule

None.
