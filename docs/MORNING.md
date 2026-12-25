# Report

EZ Util has everything you asked for. Nothing is published, and `main` is untouched.

## New since the last report

- **Windows Update off now holds.** It uses Windows Update Blocker, the tool you named. On both test machines nothing switched back on, not even in a five-minute test. Turning updates back on restores everything, and Microsoft Defender still gets its own updates.
- **The app downloads the blocker from Sordum's website when it is needed.** It only runs the exact version we tested, once, and then deletes it. If the website does not give the file, updates are still turned off, and the app says the lock is missing.
- **OneDrive goes fully.** If there are files in it, the app says so and gives two choices: **Move them for me** or **I'll do it first**. Every copy is compared before an original is deleted.
- **People know what to expect.** The Review screen says that Smart App Control or an antivirus may block a step. The last screen names what was left out.
- **It fits every screen,** from a small laptop to a 4K monitor.
- **The name is EZ Util everywhere.** I found no other Windows app with that name. A website, ez-util.com, and a small Roblox code library have nearly the same name.

## Not tested

- OneDrive with a signed-in account and files that are only online
- A real block by Smart App Control or another antivirus
- Windows Update staying off for days
- The network adapter tweak, because no test machine has that adapter
- Real gaming PCs, and what games gain

## Pictures

- [Optimize](https://github.com/lazardmedenica-tech/ez-util/blob/claude/easy-util-build/docs/pictures/optimize.png)
- [Review](https://github.com/lazardmedenica-tech/ez-util/blob/claude/easy-util-build/docs/pictures/review.png)
- [Finished](https://github.com/lazardmedenica-tech/ez-util/blob/claude/easy-util-build/docs/pictures/finished.png)
- [Debloat, light](https://github.com/lazardmedenica-tech/ez-util/blob/claude/easy-util-build/docs/pictures/debloat-light.png)
- [Small laptop](https://github.com/lazardmedenica-tech/ez-util/blob/claude/easy-util-build/docs/pictures/small-laptop.png)

## What you do on GitHub

Use the browser on your phone, signed in to GitHub. Do the steps in this order.

**1. Merge the work**

1. Open the [pull request](https://github.com/lazardmedenica-tech/ez-util/pull/1).
2. Scroll down and tap **Ready for review**.
3. Tap **Merge pull request**, then **Confirm merge**.

**2. Lock your releases, so nobody can swap the file**

1. Open the [settings](https://github.com/lazardmedenica-tech/ez-util/settings).
2. Scroll down to **Releases**.
3. Turn on **Enable release immutability**. Do this before step 3, because it only counts for new releases.

**3. Publish the preview**

1. Open [release-preview](https://github.com/lazardmedenica-tech/ez-util/actions/workflows/release-preview.yml).
2. Tap **Run workflow**. Leave the branch on `main`.
3. Type `v0.1.0-preview` and tap the green **Run workflow** button.
4. Wait about two minutes for the green check mark.

**4. Try it on a spare PC**

1. Right-click Start and pick **Terminal (Admin)**.
2. Paste the start line from the [README](https://github.com/lazardmedenica-tech/ez-util#start-it) and press Enter.

## One question

Do you want a copy of Windows Update Blocker next to your own releases? Its license allows it, and then the lock also works when Sordum's website is down. The catch: some antivirus programs dislike tools like this one, so your release page could get a warning. I would leave it as it is.
