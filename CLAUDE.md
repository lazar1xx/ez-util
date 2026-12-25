# EZ Util

A free, open source app for Windows 10 and 11 that cleans up any PC and gets it ready for gaming.

Before anything else, read "Project rules" in docs/TEAM.md and follow them. Then read PROGRESS.md.

| Need | Read |
| --- | --- |
| Final choices | docs/DECISIONS.md |
| Tasks and testing | docs/BUILD-PLAN.md |
| Look and motion | docs/DESIGN.md, design/mockup.html |
| Exact settings | config/*.json, docs/SETTINGS.md |
| Function names and shapes | docs/ARCHITECTURE.md |
| Known traps | docs/GOTCHAS.md |
| Test results and sources | docs/RESEARCH.md |
| How cloud sessions behave | docs/SESSION-NOTES.md |

Read only what your task needs.

- Work on the branch claude/easy-util-build. Only the lead commits. Update PROGRESS.md in the same commit as the work.
- Code runs in Windows PowerShell 5.1. Scripts, XAML and JSON stay plain ASCII.
- Before a push: pwsh -NoProfile -File tests/run.ps1 -Out /tmp/out
- After a push: tools/ci-results.sh
