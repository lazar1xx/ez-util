# Design brief

> Reference copy. The brief the final design was made from. Where it differs from `docs/DECISIONS.md`, DECISIONS wins.

Easy Util should look clean, sleek and professional, and anyone should know what to press within seconds. This page is the starting point for the design phase.

## Tabs

| Tab | What people see | Main button |
| --- | --- | --- |
| Start | The hardware checklist, biggest gains first, each with plain steps | Next: Optimize |
| Optimize | Three choices: Safe, Gaming or Custom. Custom opens the full list, grouped, with labels and test results | Review changes |
| Debloat | The ready-made app list, with common junk ticked | Review removals |
| Cleanup | Quick clean, Deep clean, and links to startup and app pages | Clean now |
| Fix-it | Repairs, virus scan, restore points, and apps to reinstall | One button per repair |
| Apps | Eight apps with icons and checkboxes | Install selected |
| Myths | Popular tweaks we skip, each with the test that shows why | None |
| Guides | Undervolting, G-Sync, launchers and drivers | None |

## What happens when someone presses Apply

1. **Review:** a plain list of every change, with warnings at the top
2. **Restore point:** the app makes one and confirms it worked
3. **Progress:** one bar, with the current step in plain words
4. **Finished:** what worked, what did not, and a Restart button if needed

## Warnings to write into the design

| Where | Wording |
| --- | --- |
| Windows Update off | “Your PC will stop getting security fixes, and Microsoft Store downloads will stop working. This stays off until you turn it back on.” |
| Memory Integrity off | “This can add a little FPS, but it makes it easier for harmful drivers to get in.” |
| Removing Edge | “Import your bookmarks and passwords into Chrome or Brave first.” |
| No restore point | “Windows couldn’t make a restore point. If you continue, you can’t roll everything back.” |
| Unproven tweak | “We found no good test showing this helps.” |

## Style goals

- Clean and sleek, with plenty of space and one accent color
- Dark and light versions that follow the Windows setting
- Simple motion only: soft tab changes, a smooth progress bar, gentle button feedback
- Large, readable text and strong contrast
- Fits a small laptop screen without crowding

## Order of work

- [ ] Overall style: colors, text and buttons
- [ ] Main window and tab layout
- [ ] Each tab, starting with Start and Optimize
- [ ] Review, progress and finished screens
- [ ] Animations
- [ ] Final review and approval
