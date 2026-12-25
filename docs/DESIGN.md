# Design

The look is called "Split". What you choose stands in the left panel, and what is in it stands on the right as one tidy list. The owner picked it on December 25, 2026, and asked for "sleek, clean and very organized and easy to look at". So: few things on a screen, no decoration, no neon, one soft color.

`design/mockup.html` is the final design. It opens in any browser and is clickable. This page gives the numbers and the rules behind it. If they differ, the mockup wins on looks and `config/*.json` wins on text.

See any screen directly, for example `mockup.html?screen=Review&theme=light`. The options are listed at the top of the file. `tools/shoot-mockup.sh` pictures all of them.

## Window

- 1040 x 700 to start. The window grows on big screens and shrinks a little on small ones (`Get-EuFit`).
- **Left panel:** 300 wide, full height, 28 padding at the sides. From top to bottom: the logo and name (48 high), the title, one quiet line, the choices, and at the bottom the count and the main button. This order is the same on every screen.
- **Right side:** a row of 48 with the eight tabs as plain words and the three window buttons (46 x 48). Below it the page, with 26 above and 36 at the sides. It stops growing at 1000 wide.
- A window lower than 640 is "short": rows and air get smaller. One narrower than 1030 is "narrow": the sides are 24 and the tabs stand closer.

## Logo

A hexagon with three spokes at 60% strength and a dot in the middle, in white, 24 px, 10 left of the name. The taskbar shows it on a tile in the panel color. The shape is in `src/ui/Window.xaml` and `New-EuAppIcon`.

## Color

| Name | Dark | Light | Used for |
| --- | --- | --- | --- |
| bg | `#1B1D1E` | `#FFFFFF` | Right side |
| panel | `#25292A` | `#FFFFFF` | The close question |
| line | `#2E3233` | `#E6EAEB` | Thin lines between rows, empty progress bar |
| line2 | `#4A5153` | `#C3CBCD` | Borders of buttons and switches, scroll bar |
| hov | `#25292A` | `#F2F5F6` | Under the mouse |
| tx | `#F1F3F3` | `#15191A` | Text |
| sub | `#A8AEB0` | `#596163` | Quiet text |
| acc | `#8FC3CF` | `#1B4A56` | Ticked boxes, the open tab's line, big numbers, links, progress |
| onacc | `#0E2A32` | `#FFFFFF` | Text and ticks on acc |
| ckline | `#788285` | `#7A8587` | Empty box border |
| warn | `#FFB86B` | `#8A4000` | Warnings |
| side | `#173B45` | `#1B4A56` | Left panel |
| sidetx | `#FFFFFF` | `#FFFFFF` | Text on the panel |
| sidesub | `#B5CDD3` | `#C3D9DE` | Quiet text on the panel |
| pick | `#24505C` | `#2A5D6A` | The picked choice |
| sideline | `#4C7480` | `#6C939D` | Border of the second button on the panel |
| btn | `#FFFFFF` | `#FFFFFF` | Main button |
| btntx | `#12323B` | `#12323B` | Text on the main button |
| btnh | `#DDEBEE` | `#DDEBEE` | Main button under the mouse |

One accent color only. Text must keep a contrast of 4.5 to 1 or better. All pairs were calculated: the lowest is 5.0, quiet text on a picked choice in light.

## Text

- **Headings:** Albert Sans SemiBold, drawn from the letter shapes in `config/heading-font.json`, so there is no font file. **Text:** Segoe UI Variable Text, or Segoe UI. The mockup shows Open Sans where Segoe UI is missing.

| Use | Size / line height | Weight |
| --- | --- | --- |
| Percentage while working | 96 / 100 | Semibold |
| Big number | 60 / 62 | Semibold |
| Title in the left panel | 34 / 40 | Semibold |
| Title on the page | 26 / 32 | Semibold |
| Title above a list | 18 / 24 | Semibold |
| Row name, choices, buttons | 15 / 20 | Semibold |
| Tabs, notes | 14 / 20 | Regular, the open tab semibold |
| Small labels | 13 / 18 | Regular |

Nothing smaller than 13. Sentence case everywhere.

## Parts

- **Main button:** white, full width of the panel, 46 high, radius 8, one per screen. When nothing is picked it is off, at 40% strength. A second button below it is clear with a border, 44 high.
- **Choice:** 58 high, radius 8, a ring of 18 with a dot, a name and a line that explains it. The picked one gets the `pick` color behind it. Long lists on the left (Start, Myths, Guides, the steps while working) are 38 high, without a ring.
- **Row:** 56 high with a thin line above, and one below the last. Box, name (200 wide), note on the same line, and something small at the end. The whole row is clickable. In two columns, without notes, rows are 42 high.
- **Checkbox:** 20 x 20, radius 5. Its border gets darker or lighter under the mouse.
- **Tabs and groups:** plain words, 20 apart. The open one is semibold with a line of 2 px under it. The words do not move when another one opens.
- **Switch with two sides:** a border, 3 padding, radius 9. The picked side fills with acc.
- **Small button on the page:** 36 high, radius 7, clear with a border.
- **Icons:** only a triangle for warnings, a tick and a dash. Tabs and apps have none.

## Motion

Few and quiet. All of it is off when Windows animations are off.

| What | How |
| --- | --- |
| New screen | The page fades in and rises 6 px in 200 ms |
| Buttons, boxes and choices | Change color in 160 ms, and shrink to 98.5% while pressed |
| Progress bar | Moves smoothly to each new value |

## Screens

**Start.** Eight hardware checks on the left, biggest gains first. The first one is open. Its buttons open Task Manager (`taskmgr`), display settings (`ms-settings:display`), storage (`ms-settings:storagesense`) and System Information (`msinfo32`). The main button is "Next: Optimize".

**Optimize.** Safe, Gaming and Custom on the left. Opens on Gaming. Safe shows 6 tweaks and Gaming shows 10, all ticked. "Debloat Windows" stands for everything ticked on the Debloat tab. Custom starts with nothing ticked and adds the five groups, plus the "Apply / Windows default" switch.
- A ticked tweak with a warning shows the warning text in place of its note.
- With "Windows default" on, each row says "Goes back to: ..." and the ticks start empty.

**Debloat.** Edge, OneDrive and Copilot on top, then the list picked on the left: "Common junk" (all ticked) or "Useful to some people" (none ticked). 18 items are ticked at the start.

**Cleanup.** Quick clean, Deep clean, and two rows that open Windows pages. Only "Temp files" is ticked at the start.

**Fix-it.** "Repairs" or "Put things back" on the left, six rows each. Each button does one thing.

**Apps.** Eight apps in one list, none ticked at the start.

**Myths and Guides.** The list on the left, one item with its text on the right. Myths link to the test; Guides link to where the advice comes from.

**Review.** "Read these first" on top, then "Settings to change" and "Apps to remove" in three columns. The Edge warning holds the Chrome or Brave choice. The main button counts the changes: "Apply 27 changes". When going back to defaults it says "Put back 3".

**Working.** The steps on the left. A large percentage, the current step and one bar on the right. The tabs are dimmed and off.

**Finished.** Says "All done" or "Almost everything worked", then one line for each result. "Restart now" and "Later" appear only when a restart is needed. Restart now restarts the PC after a clear click, never by itself.

**Couldn't make a restore point.** "Try again" is the main button, then "Stop here". "Continue anyway" stands on the right, under the text, in the warning color. In the left panel it would be where "Clean now" was, and a second click would hit it.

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

The mockup shows Windows 11. On Windows 10 the same screens have a few other rows, square window corners and Segoe UI as the font.

The curly apostrophes in the mockup are right. In code, write them as described in GOTCHAS.
