# Progress

Active session: cse_01PAdN9b6Zxr3hvHfrnHR4kS, 2026-12-24 12:52 UTC

Update this file in the same commit as the work. Status is one of: to do, working, done, parked, not possible here.

## Now

Next task: 4.8 (ui-builder), 5.5 to 5.10 and 6.2, 6.3 (windows-specialist), 5.3 (lead)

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
| 4.8 | One tweak all the way through | working |  |
| 5.1 | Confirm the three "check first" tweaks | done | All three confirmed from Microsoft and Cloudflare pages; sources in docs/SETTINGS.md |
| 5.2 | Optimize tab | working |  |
| 5.3 | Round trip for all tweaks | working |  |
| 5.4 | Review, Working, Finished, no restore point | working |  |
| 5.5 | Debloat tab and app removal | working |  |
| 5.6 | Edge removal | working |  |
| 5.7 | OneDrive removal | working |  |
| 5.8 | Copilot removal | working |  |
| 5.9 | Windows Update off and on | working |  |
| 5.10 | Cleanup tab | working |  |
| 6.1 | Start tab | working |  |
| 6.2 | Apps tab and installs | working |  |
| 6.3 | Fix-it tab | working |  |
| 6.4 | Myths and Guides | working |  |
| 6.5 | Follow the Windows theme | working |  |
| 6.6 | Motion | working |  |
| 6.7 | Keyboard, screen readers, scaling | working |  |
| 6.8 | Nothing left behind | to do | |
| 7.1 | README | to do | |
| 7.2 | License and credits | to do | |
| 7.3 | Full safety review | to do | |
| 7.4 | Full design review | to do | |
| 7.5 | Improvement round | to do | |
| 7.6 | Morning report and draft pull request | to do | |

## Parked

Nothing yet. For each parked task: what was tried, what the error said, and what would unblock it.

## Refused by a rule

Nothing yet. For each one: what was refused, what it was for, and what the owner can do.
