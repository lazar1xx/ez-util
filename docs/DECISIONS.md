# Decisions

These are the owner's final choices. If another document says something different, this one wins. An agent may suggest a change in `IDEAS.md`, but may not make one.

## The app

| Topic | Decision |
| --- | --- |
| Name | "Easy Util" for now. It may change before the public preview, so keep it in one place in the code. |
| Who it is for | Any Windows 11 PC: fresh installs, everyday PCs, and old slow PCs that need a big cleanup. It is generic and looks the same for everyone. |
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
| Windows Update off | Custom only, with a warning. It stays off until the user turns it back on. No timed pause. |
| Edge, OneDrive and Copilot | Ticked by default and completely removed. "No questions asked": no extra pop-ups. The Review screen carries the Edge reminder. |
| Debloat list | Ready-made, and people can edit it. |
| Install list | Steam, Epic Games, Battle.net, EA app, Ubisoft Connect, Discord, Chrome and Brave. Keep it simple. |
| Myths and Fix-it | Both are in. |
| Left out | Saved setups, a button that reapplies them, a timed update pause, and anything that scans. |

## Design

- The look is "Volt": near-black with lime green, tabs down the left side. The owner picked it from three.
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
| ORIGINAL-PLAN says OneDrive removal "moves" files | It copies them, never moves them, and stops if any file fails. |
| ORIGINAL-PLAN does not list usage data under a mode | "Usage data off" is in the Gaming preset. It turns off one service, DiagTrack. |
| RESEARCH says recording costs 2 to 3% | That figure is for Nvidia's recorder. Windows' own recorder cost about 1 FPS, and that is what the app shows. |
| ORIGINAL-PLAN calls the Design phase "next" | The design is finished. Foundation is next. |

## Small exceptions to "no reading"

Each of these keeps people safe. Do not add more without writing them in `IDEAS.md` first.

- The Windows light or dark setting, to pick the theme.
- Whether the restore point really exists.
- Whether a value the app just wrote is really there, for "Checking everything worked".
- Where Desktop, Documents and Pictures point, only while removing OneDrive.
- Whether Chrome or Brave is installed, only while removing Edge.
- The active network adapters, only for the two network tweaks.
- Which account is signed in, so settings go to the right person (see GOTCHAS).

## Still open, for the owner

- Is "Easy Util" the final name? Similar names exist, including Easy Gamer Utility, Easy System Utility and a small GitHub project called "easyutil". Settle this before the public preview.

## The owner's own setup routine

This is what he does by hand after building a PC: Atlas OS, the Chris Titus tool, drivers, stripping launchers and apps, telemetry and services off, driver settings on maximum performance, Windows Update Blocker, ISLC and timer resolution, network and USB tweaks, BIOS and XMP, GPU undervolt or overclock, no background programs, and regular maintenance. The app replaces the useful parts. `docs/ORIGINAL-PLAN.md` shows where each one went, and why some were left out.
