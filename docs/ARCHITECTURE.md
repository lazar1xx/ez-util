# How the code fits together

Written by the lead. The function names and shapes here are the agreement between the roles. Change them only through the lead.

## Ground rules for code

- Runs in Windows PowerShell 5.1: no `??`, `?.`, ternary, `&&`, or `ForEach-Object -Parallel`. ASCII only.
- Files in `src/` hold functions only, no code that runs by itself. Only `src/main.ps1` ends in a call, and `build.ps1` adds that call.
- Every function is named `Verb-EuNoun`. That prefix is how the background job finds them.
- No `$PSScriptRoot` in `src/`: the app runs from memory. Data comes from `Get-EuData`, XAML from `Get-EuXaml`.
- Text the user reads is short, plain and in sentence case. Use `[char]0x2019` for the apostrophe in scripts (helper: `ConvertTo-EuText` turns `'` into it).
- Native tools go through `Invoke-EuNative`, which checks the exit code.
- Nothing is saved: no log, no settings file, no temp file left behind.

## State

Two global hashtables, both removed when the app closes.

- `$global:Eu`, **synchronized**, shared with the background job: `Name`, `Version`, `Url`, `Raw` (embedded text by name), `Preview`, `Windows` (10 or 11), `Restore`, `User`, `Job`, `Writes`.
- `$global:EuUi`, window thread only: the window, named controls, and what is picked.

`Eu.Restore` is `none`, `made` or `declined` (the user pressed "Continue anyway").
`Eu.Preview` is on only in tests and screenshots: writes are recorded and not done.

## Core (engine-builder)

| Function | Does |
| --- | --- |
| `Initialize-Eu` | Fills `$global:Eu` |
| `Get-EuData <tweaks/apps/debloat/repairs/content>` | The parsed JSON, without the entries that are only for the other version of Windows |
| `Get-EuXaml <name>` | The XAML text, for example `Window`, `Controls`, `Theme.Dark` |
| `Invoke-EuWrite -Kind -Target -Do {}` | **The only place that changes Windows.** Records `Kind` and `Target` in `Eu.Writes`. In Preview it stops there. It refuses while `Eu.Restore` is `none`, except for `-Kind restore`, `scan` and `restart` |
| `Invoke-EuNative -File -Arguments [-Ok 0,3010] [-Target text] [-Kind native]` | Runs a tool through `Invoke-EuWrite`, throws with the exit code when it is not in `-Ok`, returns the exit code and output |
| `Get-EuUser` | `Sid`, `Root` (`HKCU:` or `Registry::HKEY_USERS\<sid>`), `Profile`, `LocalAppData`, `Same` |
| `Resolve-EuPath <path>` | Turns `HKCU:\...` into the signed-in user's key |
| `New-EuResult -Name -Status done/skipped/failed [-Detail] [-Group setting/app/clean/install/fix/restore] [-Restart] [-Id tweak id]` | One line of the outcome. `-Id` lets the last step read a setting back |
| `Invoke-EuTweak -Id -Way Apply/Default` | Runs every action of one tweak, returns one result. For `windows-update` it takes the lock off first (`Unlock-EuUpdateService`) and puts it on last (`Invoke-EuUpdateBlocker`) |
| `Test-EuTweak -Id -Way` | Reads back what was just written. Returns the names that do not match, or nothing |
| `New-EuRestorePoint` | Makes and checks the point. Returns a result; `failed` when no new point with our name exists |
| `New-EuPlan` | See below |
| `Start-EuJob -Plan` | Runs the plan in a background runspace, sets `Eu.Job`, returns at once |
| `Set-EuProgress [-Part 0..1] [-Detail text]` | Called by slow work to move the bar inside the current item |
| `Send-EuAnswer retry/stop/continue`, `Stop-EuJob` | Answer the restore point question; stop after the current item |
| `Close-EuJob [-Force]` | Frees the background runspace. The window calls it once the job is `finished` or `stopped` |

**Plans**

```powershell
New-EuPlan -Kind apply   -Tweaks 'game-mode','usage-data' -Way Apply -Apps 'Edge','Clipchamp' -Browser Chrome
New-EuPlan -Kind clean   -Ids 'temp-files'
New-EuPlan -Kind install -Names 'Steam','Discord'
New-EuPlan -Kind fix     -Ids 'reset-network'      # also the "put back" ids
```

A plan is `@{ Kind; Way; Restart; Steps }`. A step is `@{ Name; Work }`. A piece of work is `@{ Name; Group; Call; With }`, where `Call` is a function name and `With` its parameters. Step names match the mockup: "Making a restore point", "Changing settings", "Removing apps", "Checking everything worked", "Clearing temp files", "Installing Steam", or the repair's own name.

The restore point step comes first in the first job of a session, for every kind of plan that changes something. It is left out when a point was already made this session, and for `virus-scan`.

**Job**: `Eu.Job` is a synchronized hashtable: `State` (`running`, `asking`, `finished`, `stopped`), `Steps` (each with `Name` and `State` = `waiting/now/done`), `Now`, `Detail`, `Percent`, `Results`, `Restart`. When the restore point fails the job goes to `asking` and waits for `Send-EuAnswer`. Nothing has been changed at that moment. `stop` ends it as `stopped`.

## Windows (windows-specialist)

Each returns one or more `New-EuResult` objects. A thrown error becomes a `failed` result. All changes go through `Invoke-EuWrite` or `Invoke-EuNative`.

| Function | Does |
| --- | --- |
| `Remove-EuApp -Name` | Packages from `debloat.json`; missing is `skipped`. Handles Copilot too. Refuses anything on `neverList` |
| `Remove-EuEdge -Browser Chrome/Brave` | |
| `Remove-EuOneDrive` | Copies every file home, uninstalls, then empties the old folder |
| `Get-EuOneDriveState` | For Review: `none`, `empty` or `files` |
| `Get-EuBlockText <error>` | Plain words when Windows or an antivirus blocked something |
| `Invoke-EuCleanup -Id` | `temp-files`, `recycle-bin`, `old-updates`, `system-files` |
| `Invoke-EuRepair -Id` | The six repairs and four "put back" installs or switches |
| `Install-EuApp -Name [-Id] [-Source winget]` | One app through WinGet |
| `Repair-EuUpdateDefault` | Extra steps after `windows-update` goes back to default (WaaSMedicSvc) |

## Window (ui-builder)

| Function | Does |
| --- | --- |
| `Show-EuApp` | Builds the window, shows it, returns when it closes |
| `New-EuWindow [-Theme Dark/Light]` | Builds the window without showing it |
| `Set-EuView -View tab/review/work/done/norestore [-Tab name]` | Draws a screen |
| `Set-EuFit <width> <height>` | Scales the window's content, and switches to the short layout on low windows and the narrow one on narrow windows |
| `Set-EuSide -Title -Text [-Items] [-Buttons]` | Fills the left panel. Every screen calls it, then returns its page |
| `New-EuPage`, `New-EuList`, `New-EuSection` | The right side: parts under each other, rows with lines, a list with a title |
| `New-EuCheckRow`, `New-EuPlainRow`, `New-EuRowWords` | A row with a box, a row without one, and the name, note and tail inside it |
| `Open-EuLink <address or program>` | The only way the window opens pages and Windows tools |

The window reads `Eu.Job` from a `DispatcherTimer`. It never calls a `src/windows` function directly; it makes a plan and starts a job.

`EuUi` picks: `Tab`, `View`, `Mode`, `Way`, `Group`, `Flipped` (Safe/Gaming rows turned off), `Custom`, `Debloat`, `DebloatTab`, `FixTab`, `Clean`, `Apps`, `Browser`, `OneDrive` (move/later), `Pick` (open row per reading tab).

## Build

`build.ps1 [-Tag v0.1.0-preview]` writes:

- `dist/ez-util.ps1`: the whole app, ending in `Start-EzUtil`. JSON and XAML sit inside as readable text.
- `dist/ez-util.lib.ps1`: the same without the last line, for tests.

Order: header, data, `src/core`, `src/windows`, `src/ui`, `src/tabs`, `src/flow`, `src/main.ps1`.

## Tests

- `*.Tests.ps1` (Pester 5) dot-source `dist/ez-util.lib.ps1` after building it. `tests/run.ps1` builds first.
- Tests that change Windows check `$env:GITHUB_ACTIONS -eq 'true'` and are skipped anywhere else. Set `$global:Eu.Restore = 'declined'` first.
- `tests/run.ps1 -Part <name>` runs one part. GitHub gives each part its own machine, at the same time: `app`, `leftovers` and `edge`, and with `[slow]` in the commit message also `slow-apps`, `slow-repairs` and `slow-updates`. `tools/ci-save.sh` joins the reports.
- Linux runs everything that needs no Windows, with `Eu.Preview` or Pester mocks.
