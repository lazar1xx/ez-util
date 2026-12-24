# Morning report

Easy Util is built. Nothing is published, and `main` is untouched.

## What works

- All eight tabs, Review and Finished, in dark and light.
- 21 of 22 tweaks go on and back on both Windows test machines.
- Edge, OneDrive, Copilot, Clipchamp and Solitaire were really removed on Windows 11. Edge, OneDrive and Copilot were also installed for real.
- Every repair and every cleanup ran for real too.
- Last result: "all checks passed" on both machines.

## Not finished or not tested

- **Windows Update off does not always hold.** Another program sometimes switched two of its services back on. The app no longer promises that it stays off.
- The network adapter tweak: no test machine has that adapter.
- OneDrive with a signed-in account, real gaming PCs, and FPS gains.
- How the motion looks, and the buttons that open Windows' own pages.
- Smart App Control and some antivirus programs may block the script.

## Pictures

- [Optimize](https://github.com/lazardmedenica-tech/ez-util/blob/claude/easy-util-build/docs/pictures/optimize.png)
- [Review](https://github.com/lazardmedenica-tech/ez-util/blob/claude/easy-util-build/docs/pictures/review.png)
- [Finished](https://github.com/lazardmedenica-tech/ez-util/blob/claude/easy-util-build/docs/pictures/finished.png)
- [Debloat, light](https://github.com/lazardmedenica-tech/ez-util/blob/claude/easy-util-build/docs/pictures/debloat-light.png)

## Top three ideas

1. Copy Music and Videos home from OneDrive too.
2. Lock published releases, so nobody can swap the file.
3. Fit more on small laptop screens.

## What I need from you

1. Look at the pictures and the [draft pull request](https://github.com/lazardmedenica-tech/ez-util/pull/1).
2. Decide the name. Easy Util is still open.
3. Say yes or no to idea 1. It changes one of your decisions.
4. Merge the pull request. The release button only appears after that.
5. Turn on idea 2 in GitHub: Settings, Releases, "Enable release immutability".
6. Start `release-preview` under Actions, with `v0.1.0-preview`.
7. Try it on a spare PC before you share it.
