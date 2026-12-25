# Decisions log

Choices the team made while building, newest last. The owner's own decisions are in `DECISIONS.md`.

| Date | Choice | Why | Who |
| --- | --- | --- | --- |
| 2026-12-24 | One restore point at the start of the first job of a session, for every kind of job that changes something, not only Apply | Project rule 3 says "before the first change of a session". The mockup only showed it for Apply. The safer reading wins | lead |
| 2026-12-24 | The write function refuses to work until a restore point was made, or the user pressed "Continue anyway" | It makes a change before the restore point impossible, instead of only unlikely | lead |
| 2026-12-24 | `actions/checkout` is v7, not v4 | v7 is the current version, and SETUP-FILES asks for the current one | lead |
| 2026-12-24 | The repository is `lazardmedenica-tech/ez-util`, so links use that name | The handoff expected `easy-util`. The app is still called Easy Util | lead |
| 2026-12-24 | Headings use the letter shapes of Space Grotesk as plain path data, not a font file | The owner liked this font. WPF cannot use a font from memory in normal text, and a font inside the script would be a long encoded block, which GOTCHAS warns against. Path data is as readable as the icons, saves nothing on the PC, and a hidden text copy keeps screen readers working | lead |
| 2026-12-24 | Turning updates back on leaves four update tasks off | Windows keeps them off by itself on a normal PC. The list is in `docs/TEST-MACHINES.md` | lead |
| 2026-12-24 | The console window stays visible behind the app | Hidden windows together with a download are what antivirus programs look for | lead |
| 2026-12-24 | The task "Schedule Work" is turned on again with Windows Update, but not checked afterwards | On the server test machine Windows turned it off by itself three seconds later. Calling that a problem would worry the user for nothing | lead |
| 2026-12-24 | Only Desktop, Documents and Pictures are copied out of OneDrive | That is what `docs/SETTINGS.md` asks for. Everything else stays in the old OneDrive folder and online, and nothing is deleted | lead |
| 2026-12-24 | Background recording uses `HistoricalCaptureEnabled` instead of `AppCaptureEnabled` | The safety review found that the old entry turns off every Game Bar recording, also the ones the user starts. Project rule 5 says to leave Game Bar alone. The new entry is the one for "Record what happened". Windows has it off by default, so this only helps people who turned it on | lead |
| 2026-12-24 | Custom DNS leaves connections with a typed-in address alone | Windows cannot pick a DNS address for those, so going back would leave the PC without internet | lead |
| 2026-12-24 | OneDrive is not removed when the app runs as another account, when a folder cannot be found, or when its uninstaller is not signed by Microsoft | Each of these could remove the wrong person's OneDrive or lose sight of files | lead |
| 2026-12-24 | The OneDrive card says "Desktop, Documents and Pictures are copied back first." and Review adds warnings for OneDrive, Teams and apps in general | The mockup text "Your files are copied back" sounds like all files. Someone could delete the old folder and lose the rest | lead |
| 2026-12-24 | On Windows 10 the app says it is for Windows 11 and stops | Nothing was tested there | lead |
| 2026-12-24 | Deep clean no longer starts Windows' Disk Cleanup. It clears a short fixed list itself | Disk Cleanup hung for 20 minutes on both test machines. Its list also held files that can be pieces of personal files, and the graphics cache that keeps games smooth. Its card now says "Old error reports and crash files" | lead |
| 2026-12-24 | The BITS service may be Manual or Automatic after Windows Update is back on | Windows sets it to Automatic by itself while downloads are waiting | lead |
| 2026-12-24 | Turning Windows Update off looks at its services a second time at the end | On the server machine two of them were switched back on seconds later. If Windows still does it after that, the app says so | lead |
| 2026-12-24 | The source for "Forced HPET" is now overclockers.at (2018) | The old AnandTech link no longer opens, and its site sends old articles to its forum | lead |
| 2026-12-24 | Fix-it has one row the mockup does not have: "Screen flicker fix, Undo" | Project rule 4: every change needs a way back. Before, only a restore point could undo it | lead |
| 2026-12-24 | Before Edge goes, the app checks that the Chrome or Brave program file is there. It does not open it | The app runs as administrator, and a browser should not be opened that way | lead |
| 2026-12-24 | The one file people get now ends with the license texts | The font license and MIT ask for that | lead |
| 2026-12-24 | Memory Integrity is left alone, both ways, where Windows made no value for it | Turning it off made the value, and then the way back turned it on. An old driver could stop working. Where the value exists, Review still warns about old drivers | safety-reviewer, lead |
| 2026-12-24 | Six tab icons are credited to Feather and Lucide | The mockup used them. Their licenses ask for a notice | safety-reviewer, lead |
| 2026-12-24 | "Windows Update, Turn on" is read back, like every other setting | Another tool could have kept it off, and the app would have said it worked | safety-reviewer, lead |
| 2026-12-24 | "Scheduled Start" may be on or off after Windows Update is back on | Windows switches it by itself, seen on both test machines (docs/TEST-MACHINES.md) | safety-reviewer, lead |
| 2026-12-24 | The footer of Review says "9 settings to change, 18 apps to remove", and the restore point moved to the line below it | On a small screen the warnings push the list of apps out of sight, while Apply is ready | design-reviewer, lead |
| 2026-12-24 | Windows Update off no longer says "Stays off until you turn it back on". It says "Turns off automatic updates", and the warning says other programs can turn it back on | We watched it. In some runs BITS and wuauserv were switched back on within minutes, by a program of the signed-in account that we could not name. The update policy, the update scheduler and its tasks stayed off | lead |
| 2026-12-24 | Windows' update repair service is left alone | With that service off, the two services still came back. Turning off more of Windows would not help | lead |
| 2026-12-24 | OneDrive files outside the normal folders go to `Documents\From OneDrive` | One clear place, and nothing in Documents is mixed up or overwritten | lead |
| 2026-12-24 | "I'll do it first" leaves OneDrive installed and the rest goes ahead | Nobody loses files, and the other picks do not have to wait | lead |
| 2026-12-24 | If the app cannot look into the OneDrive folder, it acts as if there are files in it | Being careful costs nothing here | lead |
| 2026-12-24 | The window's content grows more slowly than the window, up to 2.2 times, and shrinks to 0.85 at the least | A big monitor shows more and is easy to read. Smaller than 0.85 is hard to read | lead |
| 2026-12-24 | The Windows checks run in parts, each on a fresh machine at the same time | Faster, and one part cannot disturb another | lead |
| 2026-12-24 | Windows Update Blocker is downloaded from Sordum when it is needed, and only the exact version we tested runs | Its license allows sharing it, but a program without readable code inside ours would make antivirus programs and people suspicious. Checking the exact file means a changed download never runs | lead |
| 2026-12-24 | Only the lock of Windows Update Blocker is used, not its other blocks | They also break Store and Xbox downloads and point Windows to a server that does not exist. The lock alone fixes what we saw | lead |
| 2026-12-24 | Our own code takes the lock off | The way back must work when Sordum's website does not. The tool's own "Enable" also left the changed rights behind | lead |
| 2026-12-24 | If the lock cannot be added, updates are still turned off, and the app says so | That is what the app did before. Failing the whole step would help nobody | lead |
| 2026-12-24 | Windows' update repair service is now locked as well | It is there to switch updates back on. The way back sets it to its normal value again | lead |
| 2026-12-24 | Services with rights of their own are never locked, and half a lock is always taken off again | The way back can only give the usual rights. On both test machines all four services have those | safety-reviewer, lead |
| 2026-12-24 | After OneDrive's own uninstaller, the app deletes its settings, two tasks, a start entry and its program folders | The owner wants OneDrive fully gone. The start entry would have installed it again at the next sign-in | lead |
| 2026-12-25 | Links now use `lazar1xx/ez-util` | GitHub says the repository moved there. The old address still leads to it, but only as long as nobody else takes the old name | lead |
| 2026-12-25 | Headings use the letter shapes of Albert Sans instead of Space Grotesk, again as plain path data | It belongs to the look the owner picked, and it is calmer. Same license | lead |
| 2026-12-25 | No icons for tabs and apps any more, so the credits for Feather and Lucide are gone | The owner wants a calm window with little in it. Nothing of theirs is used now | lead |
| 2026-12-25 | The tabs stand in the title bar | It leaves the whole height for the list, so all ten Gaming tweaks fit without scrolling, also on a small laptop | lead |
| 2026-12-25 | "Continue anyway" stands on the page and not in the left panel, and a finished cleanup leaves nothing ticked | In the new look every main button stands on the same spot. A second, impatient click must never start something | safety-reviewer, lead |
| 2026-12-25 | Windows 10 and 11 each get their own list. One mark in the data (`windows`), one place that filters | The owner asked for Windows 10. No extra tab, label or question on the screen, so it stays calm | lead |
| 2026-12-25 | On Windows 10 "Usage data off" leaves the DiagTrack service on | The free security updates seem to need it. Security updates are worth more than one service | lead |
| 2026-12-25 | "Delay big updates" is only for Windows 11 | Windows 10 gets no more of them, and the policy keeps Windows 11 from showing up | safety-reviewer, lead |
| 2026-12-25 | Mixed Reality Portal, Paint 3D, 3D Viewer, Movies & TV, Mail, Calendar, People and OneNote for Windows 10 are listed but not ticked | They can't be installed again, or can hold things that are saved nowhere else | lead |
| 2026-12-25 | No tweak that keeps a PC on Windows 10 | Microsoft says the policy stops working 60 days after support ends, and that has passed | lead |
| 2026-12-25 | The news on the taskbar of Windows 10 is a guide and not a tweak | Windows protects that setting and refused the change on a real Windows 11 machine. The app does not go around protections | lead |
