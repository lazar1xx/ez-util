# Ideas

Suggestions for the owner. Nothing here is built. The team adds at most five ideas at the end of each phase.

## Small checks that were added to keep people safe

`docs/DECISIONS.md` says the app reads almost nothing, and that new exceptions are written here first. These are read right before the change they belong to, and nothing is kept.

| What the app looks at | When | Why |
| --- | --- | --- |
| The Windows version number | When the app starts | Windows 10 and 11 need different lists. It was already read, to refuse Windows 10 |
| Whether Windows has its own check for the free security updates | Only for "Free update sign-up" | Without it, updates are missing and nothing should change |
| Whether the Memory Integrity entry exists | Only when you pick that setting | So it is not turned on where Windows never had it |
| Whether a connection has a typed-in address | Only for Custom DNS | Going back would leave such a PC without internet |
| Whether Windows Update is turned off | Only for "Reset Windows Update" | A reset cannot work then |
| Whether Microsoft Defender is the active antivirus | Only for "Virus scan" | Another antivirus may be in charge |
| Whether OneDrive's uninstaller is signed by Microsoft | Only while removing OneDrive | So no other program runs in its place |
| Whether there is any file in the OneDrive folder | When Review opens with OneDrive picked, and once more while removing it | The owner asked for it: people should know before OneDrive goes. File names are not kept |
| Whether Windows Update is locked, and by whom | Only when Windows Update is turned off or on | The lock has to come off first, and some locks only the tool itself can undo |

## Ideas

The three ideas of the first round were accepted by the owner on December 24, 2026. Music, Videos and Downloads come home from OneDrive too, and the window now fits small laptops and big monitors. Locking published releases is a setting only the owner can turn on. The steps are in `docs/MORNING.md`.

No new ideas are waiting.
