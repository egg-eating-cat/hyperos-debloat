# hyperos-debloat

Remove the junk that comes preinstalled on a Xiaomi, Redmi or POCO phone running **HyperOS**: ads, trackers, games the phone installs by itself, and duplicate apps. Everything is done from a computer over a USB cable. You do **not** need root, a Mi account, or an unlocked bootloader (all explained below).

**Tested on:** Redmi Note 13 Pro 4G (model `23117RA68G`, codename `emerald`), HyperOS 3, Android 16, global version, December 2026.
What "tested" means, honestly: these packages were removed from that phone by hand (the same adb commands), and the phone kept working. The script in this repository was then run in `--dry-run` on that phone, and its removing path was tested against a *simulated* phone (a fake adb that replays that phone's app list). It has not yet cleaned a real phone from scratch.
**Other models:** most of these packages are shared by every HyperOS phone, so the lists are a good start, but run the script in `--dry-run` mode first and read what it plans to do. See [Other models](#other-models).

> **Use at your own risk.** Everything the default list removes can be brought back (see [Undo](#undo)), but you are changing your own phone. Back up your photos and chats first.

---

## Words used in this guide

| Word | What it means |
|---|---|
| **Bloatware** | Apps the maker or the carrier put on the phone that you did not ask for. |
| **Package** | The internal name of an app, like `com.miui.analytics`. Every app has one. |
| **adb** (Android Debug Bridge) | A free program from Google that lets a computer send commands to an Android phone over USB. |
| **USB debugging** | A switch on the phone that allows adb to connect. |
| **Terminal** | The text window where you type commands (Terminal on macOS, PowerShell or Git Bash on Windows). |
| **Uninstall "for user 0"** | Built-in apps cannot be deleted from the system part of the phone without root. Instead they are removed for *you* (user 0, the main user): gone from the phone as far as you are concerned, data included, but a factory copy stays hidden, so it can be restored. A factory reset brings it back. |
| **Freeze** (`disable-user`) | The app stays on the phone but cannot run and disappears from the app list. Used when removal is refused. |
| **Dry run** | A test run that only *prints* what it would do and changes nothing. |
| **Root** | Full control of the phone's system. Needs an unlocked bootloader. Not used here. |
| **Bootloader** | The small program that starts the phone. Xiaomi locks it; unlocking it is needed to install another operating system ("custom ROM") or to root. |
| **Bootloop** | The phone keeps restarting and never reaches the home screen. Usually fixed only by a factory reset. |
| **UAD-ng** | [Universal Android Debloater Next Generation](https://github.com/Universal-Debloater-Alliance/universal-android-debloater-next-generation), a community database that rates thousands of packages: *Recommended* (safe), *Advanced* (removes a feature), *Expert* (can break things), *Unsafe* (can bootloop). |

---

## What works without a Mi account, and what does not

We chose not to create a Mi (Xiaomi) account. On HyperOS, Xiaomi blocks several adb features unless you sign in to one and turn on extra switches (like "Install via USB" and "USB debugging (Security settings)").

| Works without a Mi account | Blocked without a Mi account |
|---|---|
| `pm uninstall` and `pm uninstall --user 0` (remove apps) | `adb install` (installing apps from the computer) |
| `cmd package install-existing` (bring a removed app back) | `input` (simulating taps; "SecurityException INJECT_EVENTS") |
| `pm disable-user` on apps that sit in `/data/app` | `settings put` (changing settings from the computer) |
| `am start` (opening a settings screen on the phone) | `pm disable-user` on most system apps |
| `screencap`, `logcat` (screenshots, system log) | |
| deleting folders under `/sdcard/Android/data` | |

So: removing apps works well. Changing settings must be done **by hand on the phone** (see [Settings you must change by hand](#settings-you-must-change-by-hand)).

Some Xiaomi apps (Notes, Compass, Weather, Calculator, Screen Recorder, Scanner, Sound Recorder, ShareMe) are installed as "preloads" and answer `Failure [-1000]` when you try to remove them. They can only be **frozen**, and Xiaomi sometimes unfreezes them after an update. Running the script again re-freezes them.

---

## The clean-slate order (what we would do on a new phone)

The order matters. We learned this the hard way: right after we signed in to Google, the Play Store re-installed Temu, Candy Crush, two Mahjong games, CapCut and Mi Store, which we had already removed. The reason is the "auto-install list" ([explained below](#how-the-auto-install-works-and-how-to-kill-it)).

1. **Set up the phone without a Google account.** During first setup, skip "Sign in with Google" and skip the Mi account. Connect to Wi-Fi.
   *Trade-off:* skipping Google here also skips "copy apps and data from your old phone". If you need that restore, sign in at setup, accept that some games may arrive, and let the script remove them afterwards.
2. **Turn on USB debugging** ([how](#turn-on-usb-debugging)).
3. **Install adb on your computer** ([how](#install-adb)).
4. **Dry run:** `sh hyperos-debloat.sh --dry-run`. Read the output.
5. **Read the optional lists** (`lists/remove-google.txt`, `lists/remove-features.txt`, `lists/freeze.txt`) and delete the lines for apps you want to keep. Add the store apps you want to `lists/keep.txt`.
6. **Real run:** `sh hyperos-debloat.sh` (add `--google`, `--features`, `--freeze` or `--all` if you want those tiers).
7. **Reboot:** `adb reboot`, and check the phone starts normally.
8. **Now sign in to Google** (Settings > Google). Wait 10 minutes with Wi-Fi on, so the Play Store finishes its first-sign-in work.
9. **Run the script again.** If anything came back, it is removed again.
10. **Change the home-screen settings by hand** ([list](#settings-you-must-change-by-hand)).
11. **After every HyperOS update,** run the script again (updates can bring apps back or unfreeze them).

---

## Turn on USB debugging

On the phone:

1. Settings > About phone > tap **OS version** (on some models "MIUI version") **7 times**, until it says "You are now a developer".
2. Settings > Additional settings > **Developer options** > turn on **USB debugging**.
3. Plug the phone into the computer. On the phone, a prompt asks "Allow USB debugging?". Tick "Always allow from this computer" and tap **Allow**.
4. If the phone asks how to use USB, choose "File transfer" (some computers only connect in that mode).

## Install adb

You need adb ("platform-tools"), Google's free command-line tool.

**macOS** (with [Homebrew](https://brew.sh), a free installer for command-line tools):
```bash
brew install --cask android-platform-tools
```

**Windows:**
1. Download "SDK Platform-Tools for Windows" from Google: <https://developer.android.com/tools/releases/platform-tools>, and unzip it, for example to `C:\platform-tools`.
2. Install [Git for Windows](https://git-scm.com/download/win). It includes **Git Bash**, a terminal that can run this script.
3. In Git Bash, make adb findable: `export PATH="$PATH:/c/platform-tools"`
4. Some Windows PCs also need the Google USB driver: <https://developer.android.com/studio/run/win-usb>.

**Linux** (Debian/Ubuntu):
```bash
sudo apt install adb
```
(Fedora: `sudo dnf install android-tools`. Arch: `sudo pacman -S android-tools`.)

**Check it works** (phone plugged in, USB debugging allowed):
```bash
adb devices
```
You should see one line ending in `device`. If it says `unauthorized`, unlock the phone and tap Allow.

## Get this repository and run it

Download the ZIP from GitHub ("Code" > "Download ZIP") and unzip it, or with git:
```bash
git clone https://github.com/egg-eating-cat/hyperos-debloat.git
cd hyperos-debloat
```
Then:
```bash
sh hyperos-debloat.sh --dry-run
```
`sh` runs the script with the standard shell; it also runs with `bash` or `zsh`.

---

## The removal tiers

All lists are plain text files in [`lists/`](lists), one package per line with a short reason and its UAD-ng rating. Edit them freely.

| File | When it runs | What is in it |
|---|---|---|
| [`remove-safe.txt`](lists/remove-safe.txt) | **always** | Ads, trackers, Xiaomi app stores, duplicate Xiaomi apps, factory test tools, preinstalled third-party apps (Facebook services, Amazon, Booking, LinkedIn, Spotify, games). All UAD-ng *Recommended*, or ordinary Play Store apps. |
| [`remove-google.txt`](lists/remove-google.txt) | with `--google` | Google apps many people do not use: Gemini, YouTube, YouTube Music, Drive, Google One, Meet, Home, Wallet, Find My Device, the Google app. |
| [`remove-features.txt`](lists/remove-features.txt) | with `--features` | Removes a feature: home pull-down search, Gallery, File Manager, Calendar, SMS app, FM radio, Themes, casting, Mi account, Xiaomi Cloud, accessibility tools. Many are UAD-ng *Advanced*. **Read it line by line.** |
| [`freeze.txt`](lists/freeze.txt) | with `--freeze` | Xiaomi apps that cannot be removed (`Failure [-1000]`): Notes, Compass, Weather, Calculator, Screen Recorder, Scanner, Sound Recorder, ShareMe. |
| [`never-touch.txt`](lists/never-touch.txt) | never | The script refuses these, even if you add them elsewhere: Android and Xiaomi core parts, Play services, Play Store, WebView, the Xiaomi launcher. All UAD-ng *Expert* or *Unsafe*. |
| [`keep.txt`](lists/keep.txt) | you edit it | Store apps you installed on purpose. Everything else from a store is listed at the end of a run, and the script asks "delete it? [y/N]" (default: no). |

What the script does, step by step:

1. Checks the phone: brand, model, and that the app list looks normal (if not, it stops before changing anything).
2. Removes the auto-install list first.
3. For each package: **full uninstall** first (data included). If it is a built-in app and still there, uninstall **for user 0**. If the phone answers `Failure [-1000]`, **freezes** it instead.
4. Deletes leftover folders in `/sdcard/Android/data`, but only for packages in these lists that are gone. Other folders are never touched. It does not delete `/sdcard/MIUI` (it can hold call recordings); it only tells you it is there.
5. Lists unknown store apps and asks about each one.
6. Writes every change to `~/.hyperos-debloat/actions.log`, each line with its undo command.

Options: `sh hyperos-debloat.sh --help`.

## Undo

```bash
sh hyperos-debloat.sh --restore com.miui.gallery
sh hyperos-debloat.sh --restore-all
```
`--restore` runs `cmd package install-existing` (brings back a built-in app removed for user 0) and `pm enable` (unfreezes). Apps that came from a store were fully uninstalled: reinstall them from the Play Store. A **factory reset** brings everything back.

---

## How the auto-install works, and how to kill it

Xiaomi takes money to preinstall apps. On HyperOS this happens through Google's **Play Auto Install** (PAI): a small package named `android.autoinstalls.config.<Maker>.<model>` (on our phone `android.autoinstalls.config.Xiaomi.model`) holds a list of apps. When you sign in to Google, the Play Store reads that list and installs those apps.

What surprised us: the Play Store had **updated** the auto-install package itself, so a fresh copy lived in `/data/app` (the place for normal apps). Removing Temu and the games was useless; the updated list kept bringing them back.

The fix, which the script does first:
1. `pm uninstall android.autoinstalls.config...` (no `--user`): this deletes the **update**, leaving the old factory copy.
2. `pm uninstall --user 0 android.autoinstalls.config...`: this removes the factory copy for you.
3. Remove `com.google.android.partnersetup` (Google Partner Setup), which helps the maker's setup. Xiaomi restored it once after we removed it. It is UAD-ng *Advanced*, so it is in `remove-features.txt`, not in the default list. On our phone both were removed; we have **not** tested whether removing only the auto-install list (the default tier) is enough. If games come back, run with `--features`.

And do it **before** signing in to Google (see the [clean-slate order](#the-clean-slate-order-what-we-would-do-on-a-new-phone)).

To watch for reinstalls live: `adb logcat | grep -i "install"` while the phone is on Wi-Fi.

---

## What is safe to remove and what is not

- **Safe:** anything rated *Recommended* in UAD-ng, and ordinary store apps. That is the default list.
- **Removes a feature:** *Advanced* packages. Fine if you know what you lose (Gallery, File Manager, Themes...). In `remove-features.txt` with a note on what breaks.
- **Never:** *Expert* and *Unsafe* packages. They can break calls, permissions, the Play Store, or send the phone into a bootloop. On a phone with a locked bootloader, a bootloop is fixed only by a factory reset (you lose everything). These are in `never-touch.txt`, and the script refuses them.

Things we learned on this phone:

- **`com.mi.appfinder`** powers the **pull-down search** on the home screen. It is *Recommended* in UAD-ng, but removing it kills that search. It also asks for your advertising ID, so we left it removed. It is in `remove-features.txt`.
- **The Google app** (`com.google.android.googlequicksearchbox`) is the home-screen search bar, the Discover feed (swipe right) and "Hey Google". After removing it, a "Widget loading" box stays on the home screen until the launcher restarts: `adb shell am force-stop com.miui.home`.
- **Keep Xiaomi's launcher** (`com.miui.home`). On HyperOS, gesture navigation (swipe up to go home) only works with Xiaomi's own launcher. Third-party launchers (Niagara, Nova...) force the old 3-button bar.
- **`com.xiaomi.discover`** (Xiaomi's system-app updater): we removed it on our phone with no visible problem, but UAD-ng rates it *Expert*, so this repository does not remove it.
- **Work phones:** Outlook, Teams and Intune Company Portal need Google Play services, the Play Store and WebView, all in `never-touch.txt`. They were still installed after our cleanup, but we did not formally re-check that Intune still reports the phone as compliant. Check it in Company Portal after cleaning.

---

## Why not unlock the bootloader and install a custom ROM?

A "custom ROM" (like LineageOS) replaces HyperOS with a cleaner Android. On a Xiaomi with HyperOS, in 2026, we think it is a bad idea:

- **Xiaomi has made unlocking very hard.** Since HyperOS, you need a Mi account (reportedly at least 30 days old), you must apply through the Xiaomi Community app, wait for approval, and the limit is reportedly about one unlocked device per account per year (sources disagree on the exact numbers). In late 2025 there were reports that applications were closed or refused, and a Xiaomi support page reportedly said its phones "do not support unlocking Bootloader". See the [bootloader-unlock "wall of shame" for Xiaomi](https://github.com/zenfyrdev/bootloader-unlock-wall-of-shame/blob/main/brands/xiaomi/README.md) and [Xiaomi's own announcement of the rules](https://new.c.mi.com/global/post/673501). Treat all of this as "reported, may change".
- **No maintained ROM for this phone.** LineageOS has official builds for `garnet` (the Redmi Note 13 Pro **5G**), not for `emerald` (the 4G model, MediaTek chip). Unofficial builds exist for some sister models, but nothing we would trust on a daily phone. (Checked December 2026.)
- **Work and banking apps break.** An unlocked bootloader fails Google's **Play Integrity** check (the test apps use to see if the phone is untouched). Intune then marks the phone as non-compliant, and Outlook, Teams and many banking apps refuse to work.
- **Unlocking wipes the phone,** and a mistake while flashing can leave it unusable.

Removing apps with adb gives most of the benefit with none of these risks.

---

## Settings you must change by hand

adb cannot change settings without a Mi account, so do these on the phone. These commands open the right screens for you:

```bash
adb shell am start -n com.miui.home/.settings.MiuiHomeSettingActivity
```
Home screen settings:
- **"-1 screen"** (what appears when you swipe right): set to **None** (otherwise Google Discover or App Vault).
- **Home screen search:** turn off if you removed `com.mi.appfinder` (it no longer works anyway).
- **Don't show text** (hide app names under icons): your choice.

```bash
adb shell am start -n com.miui.home/.settings.IconCustomizeActivity
```
Icon settings: **background color** (for example Dark) and **icon size**.

Also worth checking in Settings (we did not verify these menu paths on every version; names vary):
- Settings > Passwords & security > Privacy > Ad services: turn off personalized ads.
- In each Xiaomi app you kept (Security, Files, Themes...): open its settings and turn off "Receive recommendations".
- Settings > Google > Ads: delete your advertising ID.

---

## Other models

- Packages named `com.miui.*`, `com.xiaomi.*` and `com.mi.*` are shared by almost all HyperOS phones.
- `com.mediatek.*` packages exist only on phones with a MediaTek chip; on Snapdragon phones they are simply not found and skipped.
- `com.huaqin.*` are factory tools from one manufacturing partner; other models have other names.
- The auto-install package name changes per model; the script finds it by its prefix `android.autoinstalls.config.`.
- Chinese (CN) ROMs have very different apps; these lists are for global and EEA versions.
- The script warns and asks before running on a model other than `emerald`. Use `--dry-run`, read the list, and share what you find (pull requests welcome).

The script itself is plain POSIX `sh`. It was tested on macOS with `sh`, `bash` and `zsh`. **It has not been tested on Windows (Git Bash) or Linux**; it should work, but please report problems.

---

## Mistakes we made (so you don't)

We are learning. These are the mistakes from our first cleanup, kept here on purpose:

1. **We used `pm uninstall -k`** without saying so. `-k` keeps the app's data on the phone. The goal was to delete everything. The script never uses `-k`.
2. **A loop in zsh did nothing.** In zsh, a list stored in a plain text variable is not split into words the way `sh` and `bash` do it, so the loop ran once with the whole list. The script now forces `sh` behavior and was tested under all three shells.
3. **We promised a pull-down search with the Niagara launcher,** then found that HyperOS only allows gesture navigation with Xiaomi's own launcher. Check limits before recommending a fix.
4. **We removed `com.mi.appfinder` without warning** that it powers the home pull-down search. Removing it was still right (it requests the advertising ID), but the user should have been told first. It is now in the opt-in `remove-features.txt` with that warning.
5. **We gave the user manual steps before checking what could be automated.** Try first, then hand over only what truly needs a human.
6. **We removed apps, then signed in to Google,** and the auto-install list brought games back. Hence the [clean-slate order](#the-clean-slate-order-what-we-would-do-on-a-new-phone).

What worked well: cross-checking every package against UAD-ng, logging every change with its undo command, rebooting after each round and checking the phone came back up, and watching `logcat` to catch reinstalls.

---

## Credits and license

- Package ratings come from **[Universal Android Debloater Next Generation (UAD-ng)](https://github.com/Universal-Debloater-Alliance/universal-android-debloater-next-generation)** (GPL-3.0), and our short reasons are informed by its descriptions (written in our own words). Thank you. If you prefer a graphical app, use UAD-ng directly; it works on any Android phone.
- To check the lists against the latest UAD-ng ratings: see [`tools/check-lists.py`](tools/check-lists.py).
- License: [MIT](LICENSE). No warranty.
