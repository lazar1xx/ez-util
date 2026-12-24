# Easy Util plan

The app is now called EZ Util. This page is kept as it was written.

> Reference copy. The plan as the owner approved it. Where it differs from `docs/DECISIONS.md`, DECISIONS wins.

Easy Util is a free, open source Windows 11 app that cleans up any PC and gets it ready for gaming. It suits a fresh install, an everyday PC, or an old one that has become slow. It opens from one PowerShell command, looks the same for everyone, and never scans the computer.

## How it works

1. Paste one command into PowerShell, and the app window opens.
2. Pick Safe, Gaming or Custom.
3. Read a plain list of every change before anything happens.
4. Press Apply. The app makes a Windows restore point first.
5. To go back, set any tweak to its Windows default, or roll the whole PC back with the restore point.

The app opens fresh every time and keeps nothing on the PC. The restore point belongs to Windows, not to the app.

### Going back

- **One tweak:** every tweak has a “Windows default” button. It sets the normal Windows value, not a custom value someone had before.
- **Everything:** Windows System Restore rolls back settings and system files. [Personal files stay](https://support.microsoft.com/windows/a5ae3ed9-07c4-fd56-45ee-096777ecd14e), but programs installed after the restore point are removed.
- **Removed apps:** Fix-it can reinstall Edge, OneDrive and other Windows apps.
- **Time limit:** newer Windows 11 versions may refuse restore points [older than about 60 days](https://learn.microsoft.com/en-us/windows/win32/sr/restoring-the-system).
- **If Windows cannot make a restore point:** the app says so and asks before it changes anything.

### No scanning

- The app does not look through hardware, files or programs, and it sends nothing off the PC.
- Everyone sees the same screen. Tweaks that only suit some PCs carry a label, such as “Nvidia only” or “Windows Pro only”.
- It does not read current settings either. The one exception is removing OneDrive, when it checks where Desktop, Documents and Pictures are kept so no files are lost.
- The trade-off is that the app cannot spot a problem like RAM running slow. A hardware checklist shows people how to check that themselves.

## What is in the app

| Section | What it holds |
| --- | --- |
| Hardware checklist (first screen) | The biggest gains: RAM speed, two RAM sticks, Resizable BAR, refresh rate, SSD, free space, BIOS updates and Ethernet |
| Safe | Restore point, Game Mode, GPU scheduling, windowed-game optimizations, background recording off, suggested apps and ad tracking off |
| Gaming | Everything in Safe, plus mouse acceleration off, a ready-made debloat list people can edit (Edge, OneDrive and Copilot already ticked), and delayed updates (Windows Pro only) |
| Custom | Every tweak as its own checkbox, each with its test result and any warning. Also holds tweaks marked “unproven”, a full Windows Update off switch, and a Memory Integrity off switch with a short warning |
| Cleanup | Quick clean: temp files. Deep clean: old Windows update files, leftover system files, unused apps and startup programs |
| Fix-it | Repair Windows files, reset the network, reset Windows Update, repair app installs, fix screen flicker, run a virus scan, open restore points, reinstall removed Windows apps |
| Install apps | Steam, Epic Games, Battle.net, EA app, Ubisoft Connect, Discord, Chrome and Brave. Kept short on purpose |
| Myths | Popular tweaks we left out, each with the test that shows why |
| Guides | Undervolting, G-Sync and FreeSync setup, launcher settings, and links to official drivers |

The Windows Update off switch shows a warning, then stays off until the user turns updates back on. It also stops Microsoft Store downloads, which may include Game Pass games, so the warning says that too.

Two rules apply on every PC: never remove Game Bar, and never change the power plan. Either change can slow down some AMD chips.

### Slow and well-used PCs

A used PC has files, passwords and programs that a fresh one does not, so the app follows extra rules on every PC.

- Cleanup never touches personal files or Downloads. The Recycle Bin is a separate checkbox.
- Removing Edge keeps its saved bookmarks and passwords on the PC. The change list reminds people to import them into Chrome or Brave first.
- Programs are never removed automatically. The app opens the Windows page where people choose.

Age alone does not make Windows slow. On a fast PC, [PCWorld found](https://www.pcworld.com/article/2830514/busting-pc-myths-does-reinstalling-windows-really-boost-performance.html) little difference in most tests between a year-old install and a fresh one, though two games ran faster on the fresh one. [Microsoft points to](https://support.microsoft.com/windows/b3b3ef5b-5953-fb6a-2528-4bbed82fba96) low disk space, startup programs, background apps and malware. Cleanup covers the first three, and Fix-it covers malware. An old hard drive or too little RAM needs a part, so the checklist says that plainly.

### Services stay mostly alone

The app turns off one Windows service by default: the one that sends usage data to Microsoft. Even [Atlas OS](https://github.com/Atlas-OS/Atlas) now leaves most services at their Windows defaults, because turning them off can break Windows features.

### Edge, OneDrive and Copilot

All three are ticked for full removal by default, with no extra pop-ups. The app handles the side effects by itself.

| Removed | What the app takes care of |
| --- | --- |
| Edge | Installs Chrome or Brave first, so the PC always has a browser. Windows updates may bring Edge back, and Microsoft’s official block works only on company PCs. If it returns, run the removal again. Keeps WebView2, a hidden part that other apps need. |
| OneDrive | Moves Desktop, Documents and Pictures back to their normal folders first, so no files go missing. If some files exist only online, it stops and says so. |
| Copilot | Removes the app. Nothing else depends on it. |

Fix-it can reinstall any of them.

### Your routine and where it goes

| What you do now | In the app |
| --- | --- |
| Atlas OS | Not included; our own tweaks cover the useful parts |
| Chris Titus debloat tool | Our own ready-made debloat list, with common junk already ticked |
| Install drivers | Links to the official Nvidia, AMD and Intel pages |
| Strip down launchers and apps | Guided steps, since most launchers have no official outside switch |
| Telemetry and useless services off | Ad tracking and telemetry off; risky service changes left out |
| Driver settings on maximum performance | Left out: no FPS gain in tests, and more power used at idle |
| Block all Windows updates | Custom: a full off switch with a security warning and an easy way back on. Gaming: a delay, on Windows Pro |
| ISLC and timer resolution | Left out: it helps only when RAM runs out |
| Network and USB tweaks | Custom, marked “unproven” |
| BIOS and XMP | Hardware checklist |
| GPU undervolt or overclock | Guide, with no preset values |
| Stop background programs | Opens the Windows startup apps page |

## What we take from WinUtil

We take the idea, not the program. Our app does not run WinUtil inside it, and we write our own code.

- **Borrow:** one command, a simple window, presets, and a tweak list kept separate from the code
- **Use as a reference:** check our exact settings against theirs
- **Do differently:** focus on gaming, show the proof for each tweak, and help old and slow PCs too
- **Leave out:** its Adobe blocker and BitLocker off switch

Its MIT license allows copying code if we keep the copyright notice. If we ever reuse a piece, we credit it.

## Design goals

The design gets its own phase, with no rush. The aim is a clean, sleek, professional app that feels organized the moment it opens.

- **Layout:** one tab per section, so nothing feels crowded
- **Text:** short, plain names, with details one tap away
- **Animations:** few and simple, such as smooth tab changes and a clear progress bar
- **Trust:** every change, warning and undo button is easy to see

The phase runs in order: overall style, main window, each tab, animations, then a final review.

## Game plan

There are no dates. When one phase is done, the next starts right away.

| Phase | What happens | Done when |
| --- | --- | --- |
| 1. Plan (done) | Answer the questions below and revise | The blueprint is a solid start. New ideas can join in any phase |
| 2. Confirm (done) | Check every exact setting against an official source | Each tweak has a source and an undo |
| 3. Design (next) | A phase of its own: style, layout, tabs and animations, revised until it feels right | The owner approves every screen on his phone |
| 4. Foundation | GitHub project, cloud tests, restore point, apply and undo | One tweak goes on and back perfectly |
| 5. Tweaks | Safe, Gaming and Custom, plus debloat and Cleanup | Every tweak passes apply and undo |
| 6. Extras | Hardware checklist, Fix-it, app installs, Myths and guides | Everything passes in the cloud |
| 7. Preview | Public release, marked as a preview | The one-line command works |
| 8. Version 1.0 | Fix what people report | No serious bugs are left open |

The owner builds and approves everything from his phone. Claude Code writes the code in the cloud, and GitHub’s Windows machines test every change. Nothing runs on the owner’s PC.

Cloud tests can prove that a tweak applies and undoes correctly. They cannot measure FPS, so the app shows published test results instead of promising a number.

## Questions to settle

- [ ] Is the name final? Similar names exist, including Easy Gamer Utility, a Windows tool for gamers. Settle this before the public preview.

## Decided against

- Scanning the PC
- Saved setups, or a button that reapplies them
- A timed pause for Windows updates
- A beta group before the preview
- Keeping any undo record or settings file on the PC
