# Ideas

Suggestions for the owner. Nothing here is built. The team adds at most five ideas at the end of each phase.

## Small checks that were added to keep people safe

`docs/DECISIONS.md` says the app reads almost nothing, and that new exceptions are written here first. These are read right before the change they belong to, and nothing is kept.

| What the app looks at | When | Why |
| --- | --- | --- |
| Whether the Memory Integrity entry exists | Only when you pick that setting | So it is not turned on where Windows never had it |
| Whether a connection has a typed-in address | Only for Custom DNS | Going back would leave such a PC without internet |
| Whether Windows Update is turned off | Only for "Reset Windows Update" | A reset cannot work then |
| Whether Microsoft Defender is the active antivirus | Only for "Virus scan" | Another antivirus may be in charge |
| Whether OneDrive's uninstaller is signed by Microsoft | Only while removing OneDrive | So no other program runs in its place |

## Ideas

From the last improvement round. Best first. Nothing here is built. A fourth idea, an undo button for the flicker fix, was small and is already in the app.

### 1. Also bring Music and Videos home from OneDrive

- **What:** Treat Music and Videos the same as Desktop, Documents and Pictures when OneDrive is removed.
- **Why it helps:** OneDrive can back up these folders too. The app does not check them today. They would still point into the old OneDrive folder, and files that are only online could not be opened.
- **Size:** Medium. It needs the same copy checks and tests.
- **Breaks a decision:** Yes, one line. "Small exceptions to no reading" names only Desktop, Documents and Pictures, so that line must change.

### 2. Lock published releases

- **What:** Turn on "immutable releases" in the GitHub repository settings before you publish.
- **Why it helps:** People run the file as administrator. With this on, nobody can swap the file after it is published, even with access to your account. They could still publish a new release.
- **The cost:** A fix needs a new release with a new name, and the start command in the README must change with it.
- **Size:** Small. Only you can do it.
- **Breaks a decision:** No.

### 3. Fit more on small laptop screens

- **What:** When the window is short, shrink the Safe, Gaming and Custom cards to one line each and hide the sentence under the title.
- **Why it helps:** With Windows scaling at 125% or 150%, the last choice, "Debloat Windows", is partly hidden. It is the one that removes apps, so it should be seen.
- **The case against:** You can scroll, and the Review screen lists everything again. It can wait.
- **Size:** Small to medium.
- **Breaks a decision:** No. It changes the approved look only on short windows.
