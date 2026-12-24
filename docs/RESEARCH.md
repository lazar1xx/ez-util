# Research

> Reference copy. Every test result with its source link. Where it differs from `docs/DECISIONS.md`, DECISIONS wins.

## Tested tweaks and what they gain

RAM speed, Resizable BAR and an up-to-date Windows give the most FPS. Debloating mainly frees RAM: in [LTT Labs’ November 2026 test](https://www.lttlabs.com/articles/2026/11/25/fix-windows-or-switch-to-linux), WinUtil changed game FPS by 2 at most.

These gains do not add up. Most were measured at 1080p with a fast GPU, where the CPU is the limit, so expect less at 1440p and 4K. “1% lows” means the slowest moments, which you feel as stutter.

### Check first: the biggest gains

Most of these live in the BIOS, so they go in the hardware checklist, which people work through themselves.

| Tweak | FPS effect in tests | Stability | How the app does it |
| --- | --- | --- | --- |
| Turn on XMP or EXPO | [13 games at 1080p](https://www.techspot.com/review/2866-ddr5-ram-stock-vs-xmp-expo/): about +12% on a 7700X, +11% on a 12700K, +4% on a 7800X3D and 14700K. About [+2% on a 9800X3D](https://www.tweaktown.com/news/113687/tests-show-ryzen-7-9800x3d-gains-only-2-percent-more-performance-in-games-jumping-from-ddr5-4800-to-ddr5-8000/index.html), with bigger gains in 1% lows. | Usually fine; some kits need a lower speed. Run a memory test. | Checklist: how to see RAM speed in Task Manager, then BIOS steps |
| Turn on Resizable BAR | [+2–4% average](https://techpowerup.com/review/nvidia-pci-express-resizable-bar-performance-test/27.html) in supported games on RTX 30 cards. On an RX 7900 XT, [ten games](https://www.club386.com/?p=145731) ranged from −4% to +17.5%. | Good; a few games lose FPS | Checklist: where to look it up, then BIOS steps |
| Keep Windows current | One 2024 Windows update gave a 9700X [about +13%](https://heise.de/-9852768) in Cyberpunk 2077 at 1080p. No gain when the GPU is the limit. | Better; includes security fixes | Offers a delay and a driver-swap block (Pro only); points Home users to Pause updates |
| Update the BIOS on Intel 13th/14th gen | [No measurable change](https://community.intel.com/t5/Processors/Intel-Core-13th-and-14th-Gen-Vmin-Shift-Instabilty-Update-New/m-p/1686948), per Intel | Important: lowers the risk of crashes and permanent CPU damage | Checklist: links to board makers and advice to use Intel Default Settings |
| Set the monitor to its top refresh rate | Does not raise FPS; it lets you see the frames you have. General knowledge, not a test. | Safe | Checklist: opens the Windows display page |

### On by default: safe one-click settings

These mostly smooth out dips or cut input delay. Average FPS barely moves.

| Tweak | FPS effect in tests | Stability | How the app does it |
| --- | --- | --- | --- |
| Close background apps | With YouTube and Discord open, [1% lows fell 3–10%](https://www.techspot.com/article/2503-cpu-multitasking-benchmark/) in most games on Ryzen 5600 and 5700X. Two games showed no drop. | Good | Opens the Windows startup apps page |
| Game Mode on | Average +0.5 to +1.5 FPS. [1% lows rose](https://windowsforum.com/news/windows-11-game-mode-raises-1-lows-not-average-fps.437707/) 9% in Counter-Strike 2, and more with Edge and Discord open. One laptop, four games. | Good | Registry switch, on |
| Nvidia game filters off | Filters cost [2–10%](https://www.techspot.com/news/112887-does-nvidia-app-hurt-performance-benchmarked.html); Sharpen+ is the worst. The app and its FPS counter cost nothing measurable. | Good | Guided step |
| Background recording off | Recording costs [about 2–3%](https://www.techspot.com/news/112887-does-nvidia-app-hurt-performance-benchmarked.html) | Good | Turns off Windows background capture; guided step for Nvidia Instant Replay |
| Debloat, telemetry and unneeded services | [2 FPS at most](https://www.lttlabs.com/articles/2026/11/25/fix-windows-or-switch-to-linux). Idle RAM fell 15% on a new PC and 24% on an old one. | Mixed; that test broke some developer tools and an Adobe sign-in | Pick list with a saved undo list; nothing is removed silently |
| GPU scheduling (HAGS) on | [About zero](https://www.engadget.com/2300281/hardware-accelerated-gpu-scheduling-not-best-fit-cheap-gpu-reason/) in 2020 tests, but Nvidia [Frame Generation needs it](https://support.cdprojektred.com/en/witcher-3/pc/saves/issue/2278/dlss-frame-generation-how-to-enable-hardware-accelerated-gpu-scheduling). | Good | Registry switch, then restart |
| Optimizations for windowed games on | No FPS figure. [Microsoft says](https://support.microsoft.com/topic/3f006843-2c7e-4ed0-9a5e-f9389e535952) it lowers delay in DirectX 10 and 11 games. | Good; can be turned off per game | Registry switch, on |
| Nvidia Reflex on, in each game | FPS unchanged. Delay in Overwatch fell from [25.7 to 16.8 ms](https://techpowerup.com/review/nvidia-reflex-review-test-ldat-v2/3.html) on High, with no change on Low. | Good | Reminder on the game checklist |
| Ethernet instead of Wi-Fi | No FPS change. Tested routers added a typical [6–13 ms](https://www.rtings.com/router/learn/research/wireless-latency) over Wi-Fi; wired adds almost none. | Better: fewer ping spikes | Checklist tip |

### Optional: real trade-offs, off until you choose them

| Tweak | FPS effect in tests | Stability | How the app does it |
| --- | --- | --- | --- |
| Memory Integrity (VBS) off | About +5% average in [Tom’s Hardware’s older test](https://hothardware.com/news/default-windows-setting-choke-game-performance-on-flagship-gpus). A [2026 test](https://www.xda-developers.com/windows-11-is-flipping-a-hidden-setting-next-month-that-costs-gamers-real-performance-heres-how-much/) on a 7600X found +1.7–1.9% average, with 1% lows better in one game and worse in the other. | Less protection from malicious drivers | Opt-in switch with a warning. Windows began turning it on in October 2026 but respects a manual “off” |
| GPU undervolt | About the same FPS for [47–75 W less](https://hwbusters.com/news/rtx-4090-undervolt-claws-back-47w-under-dlss-5-and-the-frame-rate-never-moves/) on one user’s RTX 4090 | Cooler and quieter; too low crashes. Every card differs. | Afterburner guide, no preset values |
| GPU overclock | [About +10%](https://www.hwcooling.net/en/tweaking-geforce-rtx-5070-overclocking-undervolt-and-cooling/8/) on one RTX 5070 in Cyberpunk 2077 at the stock power limit, with fans at 100% | Can crash; needs long testing | Same guide, no preset values |
| Ryzen PBO and Curve Optimizer | PBO gave [under 1%](https://tomshardware.com/pc-components/cpus/amd-ryzen-9-9950x3d-review/2) in games on a 9950X3D. Curve Optimizer cut temperature by [2.6–5.3°C](https://www.msi.com/blog/how-to-lower-cpu-temperature-and-improve-performance-for-amd-ryzen-7-9850x3d) on a 9850X3D, per MSI. | Can crash if set too low | BIOS guide with small steps and a stability test |
| Ryzen SMT off | [+2.6%](https://techpowerup.com/review/amd-ryzen-9-9700x-performance-smt-disabled/2.html) on a 9700X at 1080p; slightly slower on a 7800X3D | Good, but heavy multi-core work gets much slower | Note in the BIOS guide for 9700X-type chips |
| RAM cleaning (ISLC) | Helps only when [free memory runs out](https://www.ghacks.net/2018/10/29/remove-stutter-in-windows-10-games-with-intelligent-standby-list-cleaner/) and causes stutter | Good | Left out |
| Windows Xbox mode | [No FPS gain](https://www.notebookcheck.net/Windows-11-Xbox-mode-uses-less-RAM-vs-stock-Windows-11-but-it-doesn-t-result-in-more-gaming-performance.1322584.0.html); saves RAM | Good | Link to the Windows setting |
| Hardware acceleration off in Discord and launchers | [Mixed](https://www.technewstoday.com/discord-hardware-acceleration/): some games ran better, some worse, on one PC | Good | Guided step, user’s choice |

### Leave out: popular tweaks that do little or cause harm

| Tweak | What the evidence says | What the app does |
| --- | --- | --- |
| Block all Windows updates | Leaves [no security patches](https://christitus.com/windows-tool/) and misses speed fixes like the 2024 Ryzen one | Custom only, by the owner’s choice: off by default, with a warning and an easy way back on |
| Turn off Secure Boot or TPM | [Battlefield 6 requires both](https://www.ea.com/en/games/battlefield/battlefield-6/news/get-ready-for-battlefield-6). It only needs the PC to be capable of VBS and Memory Integrity. | Never touches them |
| Nvidia “Prefer maximum performance” | [No consistent FPS gain](https://www.thefpsreview.com/2019/12/04/nvidia-geforce-driver-power-mode-settings-compared/11/), and [33–42 W more](https://www.thefpsreview.com/2019/12/04/nvidia-geforce-driver-power-mode-settings-compared/5/) at idle | Recommends the default |
| High or Ultimate Performance power plan | [Ultimate barely differed from High](https://techfuelhq.com/gaming/ultimate-performance-power-plan-2026/). No solid test found for either over Balanced. Two-chiplet X3D chips [should stay on Balanced](https://windowsforum.com/news/amd-ryzen-dual-ccd-x3d-gaming-why-windows-balanced-power-plan-matters.449796/). | Never changes the power plan |
| Forced HPET and other timer commands | Forcing HPET caused [large FPS drops on Intel](https://at-web1.www.anandtech.com/show/12678/a-timely-discovery-examining-amd-2nd-gen-ryzen-results/5) in 2018 tests | Leaves them out |
| 0.5 ms timer resolution | On Windows 11, a background tool [may not affect your game](https://www.ghacks.net/2018/10/29/remove-stutter-in-windows-10-games-with-intelligent-standby-list-cleaner/) at all | Leaves it out |
| SystemResponsiveness set to 0 | Windows [resets it to 20](https://learn.microsoft.com/en-us/windows/win32/procthread/multimedia-class-scheduler-service), so nothing changes | Leaves it out |
| GPU Priority and Win32PrioritySeparation edits | [Unused, or the same as the default](https://jinshitweaks.com/registry-tweaks-that-do-nothing/) | Leaves them out |
| Network throttling and Nagle edits | [One informal test](https://www.makeuseof.com/i-tested-the-windows-network-tweaks-gamers-swear-by-and-only-one-lowered-my-ping/) saw lower ping in one game and no clear change in the others | Leaves them out |

### No good test found yet

I found no solid FPS test for these, so the app should not promise gains from them. Any that go in the app sit in Custom, marked “unproven”.

- USB power saving off
- Network adapter settings and custom DNS
- Turning off single services one at a time
- Clean driver installs
- Clearing temp files, which frees disk space
- Turning off Discord and Steam overlays

### Second research round: hardware checklist

The biggest new finding is that hardware setup mistakes can cost more FPS than most Windows tweaks give back. Four research agents covered BIOS and CPU, graphics, Windows, and network and apps.

| Checklist item | What tests show | What the app does |
| --- | --- | --- |
| Only one RAM stick | [13 games on a 9700X](https://www.techspot.com/article/3066-single-stick-vs-dual-channel-ram): 12% lower average FPS and 16% lower 1% lows at 1080p | Checklist: Task Manager shows how many slots are used |
| Resizable BAR off on Intel Arc | An A770 kept only [about 77%](https://www.tomshardware.com/news/arc-a770-loses-25-percent-performance-without-resizable-bar) of its 1080p performance | Marked as a must for Arc owners, with a BIOS guide |
| Graphics card in a slow slot | An RTX 5090 on four PCIe 4.0 lanes lost [about 10%](https://videocardz.com/newz/geforce-rtx-5090-loses-just-1-on-pcie-4-0-x16-specs-but-pcie-risers-could-spell-trouble) | Checklist: use the top slot |
| Too little RAM | [16 GB matched 32 GB in most games](https://www.techspot.com/review/3076-how-much-ram-2026); 8 GB ran badly | Checklist note |
| Two-chiplet X3D chip, such as 9950X3D | Games on the wrong half run slower. AMD’s fix relies on [Game Bar and its chipset driver](https://www.techspot.com/review/2965-amd-ryzen-9-9950x3d). | Never removes Game Bar on any PC; links to AMD’s driver |
| Games on a hard drive | No FPS figure, but one game took [over 4 minutes](https://www.techspot.com/article/3023-ssd-gaming-comparison-load-times) to load | Checklist tip |
| Lag when others use the internet | [All 11 routers tested](https://www.rtings.com/router/learn/research/router-latency) struggled in Counter-Strike 2 during a full-speed download | Router guide; no PC change |
| Smart App Control on | It can [block unsigned apps](https://support.microsoft.com/windows/smart-app-control-faq-285ea03d-fa88-4d56-882e-6698afdb7003), possibly including ours | Help page explains it; the app never turns it off |

### Second research round: new settings

| Setting | What tests show | What the app does |
| --- | --- | --- |
| Restore point first | Safety only. Windows [does not turn protection on](https://support.microsoft.com/windows/system-protection-e9126e6e-fa64-4f5f-874d-9db90e57645a) by default. | Turns it on, makes the point, and checks it worked |
| Delay updates and stop driver swaps | No FPS change. Microsoft supports these policies on [Pro and above, not Home](https://learn.microsoft.com/en-us/windows/deployment/update/waas-configure-wufb). | Pro: offers both. Home: points to Pause updates |
| Steam and Radeon recording off | Steam cost [3–5%, Radeon 4–7%](https://www.lttlabs.com/articles/2026/08/24/your-screen-recorder-wants-to-steal-your-frames). Windows Game Bar cost about 1 FPS. | Guided step |
| G-Sync or FreeSync setup | Blur Busters advises an [FPS cap at least 3 below](https://www.blurbusters.com/gsync/gsync101-input-lag-tests-and-settings/14/) the refresh rate | Guide with caps for common refresh rates |
| EXPO Ultra Low Latency | Five games: [+8–15% on a 9700X, +1–11% on a 9800X3D](https://www.techspot.com/article/3147-amd-expo-ull-ultra-low-latency-memory). Other testers saw less. | BIOS guide if the RAM kit supports it |
| Intel 200S Boost or X3D Turbo | [About +3% and +3–4%](https://www.techspot.com/review/3046-amd-x3d-turbo-vs-intel-200s-boost-overclocking/) over 12 games. One of two Intel test chips crashed. | Optional BIOS guide |
| Mouse acceleration off | No FPS change; aim feels more consistent in games that use Windows mouse settings | Optional switch |
| Multiplane overlay off | No FPS test found; used to fix flicker and stutter | Troubleshooting button only |
| Recall off | Privacy, no FPS figure. The policy is [listed for Pro](https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-windowsai), not Home. | Optional switch |

### Second research round: also leave out

- **SysMain off:** [little change on a 16 GB PC](https://www.windowslatest.com/2026/10/26/everyone-says-disabling-sysmain-speeds-up-windows-11-so-i-benchmarked-it-on-two-pcs-k4l9/), and an app opened slower on a 4 GB one
- **Memory compression off:** [far more writing to the SSD](https://www.tweaktown.com/guides/11644/i-turned-off-memory-compression-on-my-pc-and-the-numbers-told-a-different-story/index.html) and less free RAM
- **CPU security fixes off:** [no real gain on Zen 5](https://www.phoronix.com/review/amd-zen5-mitigations-off/5), tested on Linux
- **Core parking or C-states off:** no credible gain found, and it breaks two-chiplet X3D chips
- **E-cores or Hyper-Threading off:** mixed at best, with large losses in some games
- **DNS, jumbo frames and network offload edits:** no sign that they lower ping in games
- **Defender, page file and Windows Update services off:** no proven gain, with real safety or crash risk

## How WinUtil works

Our app should copy [WinUtil’s](https://github.com/ChrisTitusTech/winutil) shape: one PowerShell command that opens a window. It should differ by focusing on gaming, slow PCs and showing the proof. This comes from reading its code as of December 21, 2026.

WinUtil has 69 tweak entries, 242 installable apps and 34 removable built-in apps. Only about five tweak entries are directly about gaming, which is the gap our app fills.

| Part | How WinUtil does it | What ours does |
| --- | --- | --- |
| Launch | One command downloads and runs the latest version | Same, plus a downloadable file |
| Window | Built into Windows, nothing to install | Same |
| Tweak list | Settings files, separate from the code | Same, plus proof links and labels |
| Undo | Writes back a fixed Windows default | Same, plus a verified restore point before any change |
| Choosing tweaks | The user picks from a list or preset | Same, with a plain preview of every change |
| Testing | 66 automatic test files run on GitHub’s Windows machines | Same approach |
| Signing | The script is digitally signed | Needed too, since fresh PCs may block unsigned scripts |

The MIT license lets us reuse WinUtil code if we keep its copyright notice. We leave out its Adobe activation blocker and BitLocker off switch.

### Even WinUtil breaks things

- A user reported [Bluetooth stopped working](https://github.com/ChrisTitusTech/winutil/issues/5228) after the basic tweaks in the October 2026 version. The report was still open in November.
- A May 2026 Windows update [permanently broke](https://winutil.christitus.com/knownissues/) its Start menu tweak.
- In LTT Labs’ test, its Adobe block [stopped Creative Cloud signing in](https://www.lttlabs.com/articles/2026/11/25/fix-windows-or-switch-to-linux).

Research cannot catch these, because Windows keeps changing. Automatic cloud tests and a true undo are how the app stays safe without a beta group.
