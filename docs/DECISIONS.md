# Decisions

These are the owner's final choices. If another document says something different, this one wins. An agent may suggest a change in `IDEAS.md`, but may not make one.

## The app

| Topic | Decision |
| --- | --- |
| Name | EZ Util: the letters E and Z, then Util. Decided on December 24, 2026. The branch keeps its old name. |
| Who it is for | Any Windows 11 PC, and since December 25, 2026 any Windows 10 PC too, with extra help for Windows 10: fresh installs, everyday PCs, and old slow PCs that need a big cleanup. It is generic and looks the same for everyone. |
| How it opens | One PowerShell command opens a window, like WinUtil. |
| WinUtil | Take inspiration from it. Write our own code, and do not run WinUtil inside the app. |
| Scanning | None. No hardware, file, program or settings scan. Labels such as "Windows Pro" replace detection. |
| Saving | Nothing. No settings file, log, undo record or saved setup. The app opens fresh every time. |
| Going back | Windows restore points for everything, and "Windows default" for a single tweak. |
| Features | "Don't worry about too many features." Keep all eight tabs. |
| Testers | No beta group. |
| PowerShell blocking the script | Not a concern for now. Explain it in the README and move on. |

## Tabs and tweaks

| Topic | Decision |
| --- | --- |
| First screen | The hardware checklist. |
| Modes | Safe, Gaming and Custom. |
| Unproven tweaks | Custom only, marked "Unproven". |
| Memory Integrity off | Custom only, with a small warning. |
| Windows Update off | Custom only, with a warning. It stays off until the user turns it back on. No timed pause. Since December 24, 2026 it uses Windows Update Blocker by Sordum, the tool the owner uses himself. |
| Edge, OneDrive and Copilot | Ticked by default and completely removed. "No questions asked": no extra pop-ups. The Review screen carries the Edge reminder. |
| Files in OneDrive | Changed on December 24, 2026. An empty OneDrive is deleted fully. If there are files in it, the app says so, and moves them or lets the person do it, before OneDrive is fully deleted. |
| Being blocked | The app says before it starts that Smart App Control or an antivirus may stop a step, so people know what to expect. |
| Screen sizes | The window adapts to laptops, desktops and big monitors. |
| Debloat list | Ready-made, and people can edit it. |
| Install list | Steam, Epic Games, Battle.net, EA app, Ubisoft Connect, Discord, Chrome and Brave. Keep it simple. |
| Myths and Fix-it | Both are in. |
| Left out | Saved setups, a button that reapplies them, a timed update pause, and anything that scans. |

## Design

- Changed on December 25, 2026. The look is "Split": the choices in a panel on the left, one tidy list on the right, one soft color. The owner picked it from six. It replaces "Volt" (near-black with lime green), which looked too much like any other app built with AI.
- It must be "sleek, clean and very organized and easy to look at". Not like a video game menu, and never too much going on.
- The logo is a hexagon with three spokes and a dot in the middle. The owner chose it.
- Clean, sleek, professional and very organized, with simple animations and a simple layout.
- `design/mockup.html` is the final design. Match it. Small improvements are welcome if they keep the look. Bigger ones go in `IDEAS.md`.
- Dark and light versions follow the Windows setting.

## How the project runs

- Phases, not dates. When a phase is done, the next one starts right away.
- The owner builds from his phone with Claude Code in the cloud. Claude never gets access to his computer.
- GitHub's Windows machines test every change.

## Where older documents are out of date

| Older text | What is true now |
| --- | --- |
| RESEARCH mentions a "saved undo list" for debloat | Nothing is saved. Going back means a restore point, or a reinstall from Fix-it. |
| RESEARCH says signing is "needed too" | Not needed for the preview. It is an idea for later. |
| ORIGINAL-PLAN gives every tweak its own "Windows default" button | One "Apply / Windows default" switch in Custom does this for the whole list. |
| ORIGINAL-PLAN says OneDrive removal "moves" files | It copies them, compares every copy, and deletes the originals only after OneDrive is gone. It stops if any file fails. |
| ORIGINAL-PLAN does not list usage data under a mode | "Usage data off" is in the Gaming preset. It turns off one service, DiagTrack. |
| RESEARCH says recording costs 2 to 3% | That figure is for Nvidia's recorder. Windows' own recorder cost about 1 FPS, and that is what the app shows. |
| ORIGINAL-PLAN calls the Design phase "next" | The design is finished. Foundation is next. |

## Small exceptions to "no reading"

Each of these keeps people safe. Do not add more without writing them in `IDEAS.md` first.

- The Windows light or dark setting, to pick the theme.
- Whether the restore point really exists.
- Whether a value the app just wrote is really there, for "Checking everything worked".
- Where Desktop, Documents, Pictures, Music, Videos and Downloads point, only while removing OneDrive.
- Whether there are files in the OneDrive folder, only when OneDrive is picked.
- Whether Chrome or Brave is installed, only while removing Edge.
- The active network adapters, only for the two network tweaks.
- Which account is signed in, so settings go to the right person (see GOTCHAS).

## The owner's own setup routine

This is what he does by hand after building a PC: Atlas OS, the Chris Titus tool, drivers, stripping launchers and apps, telemetry and services off, driver settings on maximum performance, Windows Update Blocker, ISLC and timer resolution, network and USB tweaks, BIOS and XMP, GPU undervolt or overclock, no background programs, and regular maintenance. The app replaces the useful parts. `docs/ORIGINAL-PLAN.md` shows where each one went, and why some were left out.
