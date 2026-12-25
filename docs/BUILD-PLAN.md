# Build plan

Phases 1 to 3 (Plan, Confirm, Design) are done. This plan covers the rest. There are no dates. When a phase is done, start the next one right away.

`PROGRESS.md` has one line for every task here. A task is done when its "Done when" is true and pushed.

## Shape of the code

```
build.ps1                 joins everything into dist/ez-util.ps1
config/                   tweaks, apps, debloat, repairs, text (already filled in)
src/main.ps1              start, administrator rights, open the window
src/core/                 Changes, Registry, Services, Tasks, User, Restore, Jobs
src/ui/                   Window.xaml, Controls.xaml, Theme.Dark.xaml, Theme.Light.xaml, icons
src/tabs/                 Start, Optimize, Debloat, Cleanup, FixIt, Apps, Myths, Guides
src/flow/                 Review, Working, Finished, NoRestorePoint
src/windows/              Appx, Edge, OneDrive, Updates, Cleanup, Repairs, WinGet
tests/                    run.ps1 (ready), *.Tests.ps1, screens.ps1
tools/                    ci-results.sh, setup-cloud.sh, shoot-mockup.sh (ready)
```

How a change flows: picked items become a plain list of changes. Review shows that list. Apply makes the restore point, then runs each change in the background. Each one ends as done, skipped or failed, and Finished shows all three.

## Phase 4: Foundation

| # | Task | Role | Done when |
| --- | --- | --- | --- |
| 4.1 | Unpack the handoff, set up the files in `docs/SETUP-FILES.md`, push | lead | Both Windows machines report "all checks passed" |
| 4.2 | `build.ps1` joins `src` and `config` into one ASCII script | engine-builder | The built script parses in PowerShell 5.1 and runs from memory with `iex` |
| 4.3 | Engine: turn a tweak into changes, apply them, and set the Windows default | engine-builder | Tests pass for every action type: registry, list item, service, task, power setting, DNS, adapter |
| 4.4 | Restore point: turn on, make, check, and report failure | engine-builder | Success, failure and "Windows skipped it" are each tested with a stand-in; the real call is tried on `win11` and the result recorded |
| 4.5 | Background job with progress, and safe closing | engine-builder | The window stays responsive during a long fake job, and one failed step does not hide the others |
| 4.6 | Window: title bar, eight tabs, sliding highlight, dark and light | ui-builder | Screenshots of the empty tabs match the mockup's frame |
| 4.7 | `tests/screens.ps1` pictures every screen on the test machines | ui-builder | Pictures appear in `/tmp/ci/server/screens` |
| 4.8 | One tweak all the way through: Mouse acceleration | lead joins the parts | Pick, Review, Apply, Finished, then Windows default, all pass on both machines |

**The phase is done when** one tweak goes on and back perfectly.

## Phase 5: Tweaks

| # | Task | Role | Done when |
| --- | --- | --- | --- |
| 5.1 | Confirm the three `check first` tweaks | fact-checker | Each has a source, or is taken out of the data and the design |
| 5.2 | Optimize tab: Safe, Gaming, Custom, groups, warnings, "Apply / Windows default" | ui-builder | Every state in the mockup matches in dark and light |
| 5.3 | Round trip for all tweaks | test-engineer | Every tweak goes on and back on both machines, or is listed as not testable with the reason |
| 5.4 | Review, Working, Finished and "couldn't make a restore point" | ui-builder | All warnings appear with the exact wording, and failures are shown |
| 5.5 | Debloat tab, app removal and skipping | windows-specialist, ui-builder | Listed apps on `win11` are removed; missing ones are skipped quietly |
| 5.6 | Edge removal, with Chrome or Brave first | windows-specialist | On `win11` Edge is gone, WebView2 is still there, and the profile folder is untouched |
| 5.7 | OneDrive removal | windows-specialist | Tests with a fake OneDrive folder prove: files copied, a failed file stops everything, folders point back home |
| 5.8 | Copilot removal | windows-specialist | Removed if present, skipped if not |
| 5.9 | Windows Update off and on | windows-specialist, test-engineer | Every service, task and setting returns to its starting value |
| 5.10 | Cleanup tab: Quick clean and Deep clean | windows-specialist, ui-builder | Test files in the temp folders go, files in use stay, and Downloads is untouched |

**The phase is done when** every tweak passes on and back, and safety-reviewer has no "Stop".

## Phase 6: Extras

| # | Task | Role | Done when |
| --- | --- | --- | --- |
| 6.1 | Start tab from `config/content.json` | ui-builder | All eight checks show, and each button opens the right Windows page |
| 6.2 | Apps tab and WinGet installs | windows-specialist, ui-builder | All eight IDs are found by WinGet, and one small app installs on a test machine |
| 6.3 | Fix-it tab: six repairs and five "put things back" buttons | windows-specialist, ui-builder | Each button runs its steps and reports the result |
| 6.4 | Myths and Guides | ui-builder | Text and links match the data, and every link opens |
| 6.5 | Follow the Windows dark or light setting while open | ui-builder | Changing the setting changes the window |
| 6.6 | Motion, and no motion when Windows has it turned off | ui-builder | Matches DESIGN, and nothing moves with animations off |
| 6.7 | Keyboard, screen reader names, small laptop, 125% and 150% scaling | ui-builder, design-reviewer | The whole flow works without a mouse and nothing is cut off at 1366 x 768 |
| 6.8 | Nothing left behind | test-engineer | A before-and-after check of the temp folder, the profile and the registry finds only the picked changes |

**The phase is done when** everything passes in the cloud, and design-reviewer and safety-reviewer have no "Stop".

## Phase 7: Preview, ready for the owner

| # | Task | Role | Done when |
| --- | --- | --- | --- |
| 7.1 | README: what it does, the command, what it changes, how to go back, what is not tested, screenshots | lead | A first-time user could follow it |
| 7.2 | `LICENSE` and `THIRD-PARTY-NOTICES.md` are right | safety-reviewer | Every reused piece is listed |
| 7.3 | Full safety review of the built script | safety-reviewer | No "Stop" findings |
| 7.4 | Full design review of every screen | design-reviewer | No large differences from the mockup |
| 7.5 | Improvement round | improver | Small ideas done, big ones in `IDEAS.md` |
| 7.6 | Morning report (below), and one draft pull request to `main` | lead | The owner can read it on his phone in two minutes |

**Stop here.** The owner decides the name, merges, and starts the `release-preview` workflow himself.

## Phase 8: Version 1.0

After the preview: fix what people report. Done when no serious bugs are open.

## Phase 10: Windows 10

The owner asked for it on December 25, 2026: the app runs on Windows 10 too, and helps the people who stay on it.

| # | Task | Done when |
| --- | --- | --- |
| 10.1 | Start on Windows 10, with its own list of tweaks, apps and guides | The lists are right for 10 and 11, tested on every machine |
| 10.2 | Help with the free security updates | The app never gets in the way of signing up, and Fix-it can help |
| 10.3 | A third test machine that is close to Windows 10 | `server22` reports with the others |
| 10.4 | README and documents | They say what is not tested on Windows 10 |
| 10.5 | Safety and design review | No "Stop" findings |

## Testing

- `tests/run.ps1` runs on three machines for every push: `server` (Windows Server 2025, normal Intel/AMD type), `win11` (real Windows 11, ARM type) and `server22` (Windows Server 2022, the closest to Windows 10).
- **They can prove** that settings go on and back, apps are removed or installed, the window opens, and what every screen looks like.
- **They cannot prove** FPS gains, BIOS steps, gaming graphics cards, a signed-in OneDrive, Windows 11 on a normal gaming PC, or a real Windows 10. Say so in the README.
- Tests that change Windows run only when `$env:GITHUB_ACTIONS` is `true`.
- A round trip reads the value first, applies, checks, sets the Windows default, checks again, then restores the first value.
- If a machine cannot run a test, mark it skipped with the reason. Never count a skip as a pass.

## Morning report

Write `docs/MORNING.md`, and post the same text as the last message. Keep it under 300 words, in plain language:

1. **What works**, and how it was tested
2. **What is not finished or not tested**
3. **Pictures** to look at: links to three or four screenshots
4. **Top three ideas** from `IDEAS.md`
5. **What I need from you**, as a short numbered list

If the work stops early, write the report anyway with what is true at that point.
