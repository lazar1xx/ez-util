# Report

EZ Util now runs on Windows 10 too, with its own lists and extra help for the people who stay on it. It is ready to go out as `v0.1.2-preview`. I published nothing and did not touch `main`.

## New since v0.1.1-preview

- **Windows 10 works,** from version 2004 on. The app shows only what fits your version of Windows.
- **Free security updates until October 12, 2027.** On Windows 10 the Start tab opens with how to sign up. "Free update sign-up" in Fix-it helps when Windows Update has no "Enroll now".
- **The app does not get in the way of that sign-up.** On Windows 10 "Usage data off" leaves on the service it seems to need.
- **Extra cleaning for Windows 10:** Cortana. Older apps that can't be installed again are not ticked and get a warning.
- **Two new guides:** moving to Windows 11, and turning off the news on the taskbar.
- **Your laptop's error,** `-2146498554`. The app now says that Windows has to restart first, with a button for it.

## Not tested

- **A real Windows 10 PC.** GitHub has none. I tested on Windows Server 2022, which is close to it. Removing the Windows 10 apps and the sign-up help are only tested with stand-ins
- Whether Windows 10 lets Edge be removed. If not, Edge stays and the app says so
- The restart message on a PC that is really waiting for an update
- OneDrive with a signed-in account, and a real block by an antivirus
- The network adapter tweak, and what games gain

## Picture

- [The Start tab on Windows 10](https://github.com/lazar1xx/ez-util/blob/claude/easy-util-build/docs/pictures/windows10.png)

## What you do on GitHub

**1. Merge the work**

1. Open the [pull requests](https://github.com/lazar1xx/ez-util/pulls) and tap the newest one.
2. Scroll down and tap **Ready for review**, if it is there.
3. Tap **Merge pull request**, then **Confirm merge**.

**2. Publish the new version**

1. Open [release-preview](https://github.com/lazar1xx/ez-util/actions/workflows/release-preview.yml).
2. Tap **Run workflow**. Leave the branch on `main`.
3. Type `v0.1.2-preview` and tap the green **Run workflow** button.
4. Wait about two minutes for the green check mark.

**3. Try it, best on a spare Windows 10 PC**

1. Right-click Start and pick **Windows PowerShell (Admin)** or **Terminal (Admin)**.
2. Paste the start line from the [README](https://github.com/lazar1xx/ez-util#start-it) and press Enter.
