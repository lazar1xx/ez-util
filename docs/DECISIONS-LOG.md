# Decisions log

Choices the team made while building, newest first. The owner's own decisions are in `DECISIONS.md`.

| Date | Choice | Why | Who |
| --- | --- | --- | --- |
| 2026-12-24 | One restore point at the start of the first job of a session, for every kind of job that changes something, not only Apply | Project rule 3 says "before the first change of a session". The mockup only showed it for Apply. The safer reading wins | lead |
| 2026-12-24 | The write function refuses to work until a restore point was made, or the user pressed "Continue anyway" | It makes a change before the restore point impossible, instead of only unlikely | lead |
| 2026-12-24 | `actions/checkout` is v7, not v4 | v7 is the current version, and SETUP-FILES asks for the current one | lead |
| 2026-12-24 | The repository is `lazardmedenica-tech/ez-util`, so links use that name | The handoff expected `easy-util`. The app is still called Easy Util | lead |
