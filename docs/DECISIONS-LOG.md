# Decisions log

Choices the team made while building, newest first. The owner's own decisions are in `DECISIONS.md`.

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
| 2026-12-24 | "Fix screen flicker" says that the restore point can undo it | It is the only repair that changes a setting and has no undo button of its own | lead |
| 2026-12-24 | Only Desktop, Documents and Pictures are copied out of OneDrive | That is what `docs/SETTINGS.md` asks for. Everything else stays in the old OneDrive folder and online, and nothing is deleted | lead |
