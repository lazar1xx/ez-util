# Ideas

Suggestions for the owner. Nothing here is built. The team adds at most five ideas at the end of each phase.

## Small checks that were added to keep people safe

`docs/DECISIONS.md` says the app reads almost nothing, and that new exceptions are written here first. These are read right before the change they belong to, and nothing is kept.

| What the app looks at | When | Why |
| --- | --- | --- |
| Whether the Memory Integrity entry exists | Only when it goes back to the Windows default | So it is not turned on where Windows left it off |
| Whether a connection has a typed-in address | Only for Custom DNS | Going back would leave such a PC without internet |
| Whether Windows Update is turned off | Only for "Reset Windows Update" | A reset cannot work then |
| Whether Microsoft Defender is the active antivirus | Only for "Virus scan" | Another antivirus may be in charge |
| Whether OneDrive's uninstaller is signed by Microsoft | Only while removing OneDrive | So no other program runs in its place |
