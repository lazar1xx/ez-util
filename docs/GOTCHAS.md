# Known traps

Read the section for your part before you write code. These come from reading WinUtil and Win11Debloat, Microsoft's documentation and general experience. None of our own code has run on Windows yet, so confirm anything marked "Confirm" on a test machine first.

## PowerShell 5.1

- **ASCII only.** Windows PowerShell 5.1 reads a script without a byte-order mark as the old Windows encoding, and `irm` can decode a GitHub download the same way. Curly quotes and dashes turn into garbage. Use `&#x2019;` in XAML, `\u2019` in JSON and `[char]0x2019` in scripts. `tests/run.ps1` checks this.
- **`New-Item -Force` on an existing registry key wipes the key.** Create a key only when `Test-Path` says it is missing.
- **`irm | iex` has no file path.** `$PSScriptRoot` and `$PSCommandPath` are empty, so XAML, JSON and icons must all be inside the one script. `build.ps1` does this.
- **Asking for administrator rights** starts a second PowerShell. With no file path, start it with the same download command, using an address that `build.ps1` writes in. If the user says No to the Windows prompt, exit with one plain sentence.
- **TLS.** Add Tls12 to `[Net.ServicePointManager]::SecurityProtocol` before any download.
- **`Checkpoint-Computer` and the Appx commands** belong in Windows PowerShell 5.1. If someone runs the command in PowerShell 7, reopen in `powershell.exe`.
- **Native tools** such as DISM, sfc and winget report through exit codes, not errors. Check the exit code every time.

## The right user

- If a standard user types a different administrator's password, `HKCU` belongs to the administrator, not to them. Compare the owner of the running `explorer.exe` with the current account. If they differ, write to `HKU\<their SID>` and use their profile folders.
- Machine-wide settings (`HKLM`) are not affected.

## Restore points

- System Protection is often off on a new PC. Run `Enable-ComputerRestore` on the Windows drive first.
- Windows skips a second point within 24 hours and only shows a warning. Set `SystemRestorePointCreationFrequency` to 0, make the point, then put the value back as it was (delete it if it was not there).
- `Checkpoint-Computer` can finish without making anything. List the points before and after, and trust only a new one with our name on it.
- Windows Server has no System Restore, so the `server` machine cannot test it. Put the call behind one function that tests can replace. Try the real thing on `win11` and record what happens. Confirm.
- Newer Windows 11 versions may refuse points older than about 60 days.

## WPF

- `XamlReader` cannot load `x:Class`, designer attributes or event handlers. Leave them out, use `x:Name`, and add handlers in PowerShell.
- **Never do slow work on the window's thread.** Run jobs in a background runspace, pass progress through a synchronized hashtable, and update the window from a `DispatcherTimer`.
- Closing the window during a job must ask first, then stop safely after the current step.
- Use `WindowChrome` for the custom title bar, so snapping, dragging and double-click to maximize keep working. On Windows 11, ask for rounded corners with `DwmSetWindowAttribute` 33 = 2. A maximized window needs an extra margin or its edges are cut off.
- Put colors in one ResourceDictionary per theme and use `DynamicResource`.
- `UseLayoutRounding` and `SnapsToDevicePixels` keep lines sharp at 125% and 150% scaling.
- Screenshots: `RenderTargetBitmap` works without a visible window. Call `Measure`, `Arrange` and `UpdateLayout` first, and jump animations to their end.
- Turn motion off when `SystemParameters.ClientAreaAnimation` is false.
- Every control needs a name for screen readers (`AutomationProperties.Name`) and must work with Tab, Space and Enter.

## Settings

- Mouse values are text (`REG_SZ`), not numbers. The registry change waits for the next sign-in unless you also call `SystemParametersInfo` with `SPI_SETMOUSE`.
- `DirectXUserGlobalSettings` holds several settings in one line of text. Change only `SwapEffectUpgradeEnable`.
- Broadcast `WM_SETTINGCHANGE` after theme and Explorer changes. Do not restart Explorer without saying so in Review.
- A policy that needs Windows Pro does nothing on Home. Keep the label and do not call it a failure.
- Some scheduled tasks belong to SYSTEM and refuse changes. Report them and carry on.
- `WaaSMedicSvc` is protected. `Set-Service` fails on it, even for administrators.

## Removing things

- **Edge:** its own `setup.exe` refuses to uninstall until it is unlocked. The steps are in `docs/SETTINGS.md`. Leave out `--delete-profile`, or bookmarks and passwords are lost. Win11Debloat treats exit codes 0, 19 and 29 as success (29 means restart). Windows updates may bring Edge back, so never promise it stays gone.
- **Order for Edge:** confirm that Chrome or Brave opens before removing Edge.
- **WebView2 is not Edge.** Many launchers need it. Check that it is still there afterward.
- **OneDrive** can hold the only copy of someone's Desktop, Documents and Pictures. Copy first, and delete an original only when its copy is exactly the same and OneDrive is gone. While OneDrive still runs, deleting a file also deletes it online. A folder that is a link can make the "copy" and the original one and the same file, so stop when there is a link on either side. A missing folder on a drive that is not plugged in is not an empty folder. If one file fails, stop and change nothing. An online-only file can look normal but have no data on the PC.
- **Apps:** use `Remove-AppxPackage -AllUsers` and `Remove-AppxProvisionedPackage -Online`. A missing app is a skip, not an error.
- `DISM /StartComponentCleanup` is fine. Never add `/ResetBase`.
- DISM answers -2146498554 (`0x800F0806`) while Windows still has to restart to finish an update. It then does nothing. Seen on the owner's laptop. The app asks for a restart.
- Do not start Disk Cleanup. It does its work but stays open until the mouse moves, 20 minutes long on both test machines.

## Installing things

- WinGet may be missing or old on a fresh PC. Offer "Repair app installs" instead of failing silently.
- `Repair-WinGetPackageManager` without `-Latest` looks on GitHub for the version that is on the PC. The Windows 11 test machine has 1.30.319, which was never published there, so it said "Not Found". With `-Latest` it works.
- When the app runs as administrator, some installers put the program in the administrator's profile. Confirm this for Discord and Brave.
- Installs must still work when Windows Update is off. Microsoft Store installs will not, so say so for Copilot.

## Windows Update Blocker

- Sordum's website sometimes shows a "One moment, please" page instead of the file. The app then says so and goes on without the lock. Do not look for a way around that page, and do not take the file from another website: WinGet's copy did not match its own check either.
- The lock is on the registry keys of the services. Windows itself answers "Access is denied" to `Set-Service`, `sc.exe` and `services.msc` until the lock is off.
- With only its lock switched on, the tool leaves the keys inside a service (`Parameters`, `Security`) without any rights, so not even an administrator can read them, and makes Administrators the owner of the service key. `Repair-EuLock` and `Reset-EuKeyRight` put that right. With its own settings the tool does not do this.
- A script block that is handed to another function sees that function's variables first. `$name` in `Unlock-EuUpdateService` was once overwritten that way.
- `Get-Acl` cannot read a registry path in the form `-LiteralPath` in Windows PowerShell 5.1. Use `RegistryKey.GetAccessControl`.
- Giving a key back to SYSTEM needs `SeRestorePrivilege`, and taking it needs `SeTakeOwnershipPrivilege`. Administrators have both, but switched off.

## Being blocked

- Antivirus programs dislike scripts that remove apps or stop updates. Keep the code readable, never hide or encode it, and never turn protection off to get past it. If something is blocked, explain it and stop.
- Smart App Control can block unsigned scripts. The README explains it. The app never turns it off.
- When a program is blocked, Windows answers with error 4551 (Smart App Control), 1260 (a rule on the PC), 225 or 226 (antivirus). `Get-EuBlockText` turns these into plain words.

## Windows 10

- GitHub has no Windows 10 machine. `server22` (Windows Server 2022, build 20348) is the closest: the app uses its Windows 10 lists there. It has no Store apps, no WinGet and no `ClipESUConsumer.exe`.
- On Windows 10 never turn off `DiagTrack`: the sign-up for the free security updates seems to need it.
- `Microsoft.MSPaint` is Paint 3D. The normal Paint of Windows 10 is a plain program, and on Windows 11 it is `Microsoft.Paint`.
- `Get-EuData` hides entries for the other version. In a test, set `$global:Eu.Windows` to 10 or 11 to get that list on any machine.
- The folder `SystemApps\Microsoft.MicrosoftEdge_8wekyb3d8bbwe` can still be there and be locked by Windows. Then the empty `MicrosoftEdge.exe` can't be made. The app goes on without it and never changes the rights on that folder. Whether Edge's uninstaller then agrees is not tested.
- Windows guards some values with a driver of its own (UCPD): the news on the taskbar (`EnableFeeds`, `AllowNewsAndInterests`) and the default apps. Writing them fails, also for an administrator. `server22` does not have it, so a pass there proves nothing for these. The app never goes around it.
- `server22` starts with Windows Update turned off.
- `Start-Process -Wait` also waits for every program that the started one leaves running. In tests use `WaitForExit` with a limit.
- On `server22` a link in `C:\ProgramData` leads back to itself. Never list a whole drive or folder there with a command that follows links.
