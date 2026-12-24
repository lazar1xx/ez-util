# Design

`design/mockup.html` is the final design. It opens in any browser and is clickable. This page gives the numbers and the rules behind it. If they differ, the mockup wins on looks and `config/*.json` wins on text.

See any screen directly, for example `mockup.html?screen=Review&theme=light`. The options are listed at the top of the file. `tools/shoot-mockup.sh` pictures all of them.

## Window

- 1040 x 700 to start. Smallest size 940 x 620. It can be made larger; lists get the extra room.
- Custom title bar, 48 high: logo and name on the left, the three window buttons on the right (48 x 48 each).
- Left tabs: 196 wide, 12 padding at the sides, 4 at the top. Each tab is 46 high with a gap of 4, corner radius 10, a 19 px icon, 12 between icon and text. Myths and Guides sit 20 lower than the rest, because they are for reading.
- Main panel: fills the rest, 12 from the right and bottom edges, radius 14. Inside: 24 top, 28 at the sides.
- Bottom bar: at least 75 high, a line above it, a bold first line with a quiet second line on the left, buttons on the right.

## Color

| Name | Dark | Light | Used for |
| --- | --- | --- | --- |
| bg | `#0D0F12` | `#E4E8DF` | Window |
| panel | `#14171C` | `#FCFDFA` | Main panel |
| raise | `#1A1E24` | `#F0F3EB` | Cards |
| line | `#23282F` | `#DFE4D8` | Thin dividers |
| line2 | `#2F3640` | `#C6CDBD` | Button and card borders, empty progress bar |
| tx | `#F2F4F1` | `#171B12` | Text |
| sub | `#A7B0BA` | `#515A49` | Quiet text |
| acc | `#C9F24B` | `#C9F24B` | The picked mode and the picked side of a switch |
| onacc | `#12160A` | `#12160A` | Text on acc |
| accsub | `#33400F` | `#33400F` | Quiet text on acc |
| cta | `#C9F24B` | `#1B2111` | Main button |
| ctafg | `#12160A` | `#D6F76B` | Text on the main button |
| ctah | `#DDFB7E` | `#303B1D` | Main button under the mouse |
| ck / tick | `#C9F24B` / `#12160A` | `#1B2111` / `#D6F76B` | Ticked box and its tick |
| ckline | `#6B7682` | `#78816F` | Empty box border |
| navon | `#1F242B` | `#FCFDFA` | Highlight behind the open tab |
| hov | `#1F242B` | `#E7EBE0` | Under the mouse, and the picked row in a list |
| ic | `#C9F24B` | `#4A6500` | Icons, big numbers, links, progress |
| warn / warnbg | `#FFB86B` / `#2A2219` | `#8A4000` / `#FBEBD8` | Warnings |

One accent color only. Text must keep a contrast of 4.5 to 1 or better.

## Text

The mockup uses Space Grotesk for headings and Inter for text. In the app:

- **Headings:** Segoe UI Variable Display, Semibold. **Text:** Segoe UI Variable Text. Both come with Windows 11. Fall back to Segoe UI.
- Space Grotesk is free to include (Open Font License) and is part of what the owner liked. Try loading it from memory, so no file is saved. Keep it only if that works on both machines and leaves nothing behind.

| Use | Size / line height | Weight |
| --- | --- | --- |
| Page title | 30 / 36 | Semibold |
| Finished title | 36 / 42 | Semibold |
| Big number | 46 / 46 | Semibold |
| Mode name, card title | 20 / 25 | Semibold |
| Row name, buttons, tabs | 15 / 20 | Medium |
| Notes | 14 / 20 | Regular |
| Small labels | 13 / 18 | Regular |

Nothing smaller than 13. Sentence case everywhere.

## Parts

- **Main button:** 46 high, radius 10, 26 side padding, one per screen. When nothing is picked it is off, at 40% strength.
- **Second button:** 44 to 46 high, clear, with a line2 border.
- **Checkbox:** 20 x 20, radius 6. The whole row is clickable.
- **Mode cards:** three equal cards, 78 high, radius 12. The picked one fills with acc.
- **Switch with two sides:** a raise background, 3 padding, radius 12. The picked side fills with acc.
- **List with details** (Start, Myths, Guides): list 292 wide, rows 46 high. The details card takes the rest, with 24 and 26 padding.
- **Warning box:** warnbg fill, radius 12, a triangle icon, the title in warn, normal text below.
- **Icons:** simple 2 px line icons. The shapes are in the `ICONS` list inside the mockup's script. App tiles use the first letters for now; swap in each app's real icon only if its license allows it.

## Motion

Few and quiet. All of it is off when Windows animations are off.

| What | How |
| --- | --- |
| Tab highlight | Slides to the new tab in 220 ms, easing out |
| New screen | Fades in and rises 6 px in 200 ms |
| Buttons, boxes and cards | Change color in 160 ms, and shrink to 98.5% while pressed |
| Progress bar | Moves smoothly to each new value |

## Screens

**Start.** Eight hardware checks, biggest gains first. The first one is open. Its buttons open Task Manager (`taskmgr`), display settings (`ms-settings:display`), storage (`ms-settings:storagesense`) and System Information (`msinfo32`). The main button is "Next: Optimize".

**Optimize.** Opens on Gaming. Safe shows 6 tweaks and Gaming shows 10, all ticked, in two columns. "Debloat Windows" stands for everything ticked on the Debloat tab. Custom starts with nothing ticked and adds the five groups, plus the "Apply / Windows default" switch.
- A ticked tweak with a warning shows the warning text in place of its note.
- With "Windows default" on, each row says "Goes back to: ..." and the ticks start empty.

**Debloat.** Edge, OneDrive and Copilot as three cards on top, then two lists: "Common junk" (all ticked) and "Useful to some people" (none ticked). 18 items are ticked at the start.

**Cleanup.** Quick clean and Deep clean as two cards, then two rows that open Windows pages. Only "Temp files" is ticked at the start.

**Fix-it.** Six repairs on the left, five "Put things back" buttons on the right. Each button does one thing.

**Apps.** Eight tiles, four in a row, none ticked at the start. A picked tile gets an accent border.

**Myths and Guides.** The list-with-details layout. Myths link to the test; Guides link to where the advice comes from.

**Review.** Warnings on top, then "Settings to change" and "Apps to remove" in three columns. The Edge warning holds the Chrome or Brave choice. The main button counts the changes: "Apply 27 changes". When going back to defaults it says "Put back 3".

**Working.** The current step in large text, a percentage, one bar, and the list of steps. The tabs are dimmed and off.

**Finished.** Says "All done" or "Almost everything worked", then one line for each result. "Restart now" and "Later" appear only when a restart is needed. Restart now restarts the PC after a clear click, never by itself.

**Couldn't make a restore point.** "Try again" is the main button, then "Stop here", then "Continue anyway" in the warning color.

## Exact warnings

| Where | Text |
| --- | --- |
| Windows Update off | Your PC will stop getting security fixes, and Microsoft Store downloads can stop working. Turn it back on in Fix-it. Windows Update Blocker, a free tool by Sordum, is downloaded to lock it. Without that lock, other programs can turn it back on. |
| Memory Integrity off | This can add a little FPS, but it makes it easier for harmful drivers to get in. |
| Store apps in background off | This stops Phone Link and calendar alerts. |
| Edge | Import your bookmarks and passwords into Chrome or Brave first. If you have neither, we install the one you pick. |
| Sticky Notes | Copy any notes you want to keep first. |
| Unproven | We found no good test showing this helps. |
| No restore point | Windows couldn't make a restore point. If you continue, you can't roll everything back. |

The curly apostrophes in the mockup are right. In code, write them as described in GOTCHAS.
