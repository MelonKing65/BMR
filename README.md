# BMR is now Iris!

BMR and BlockHem are now one macro. **[Download Iris here](https://github.com/MelonKing65/Iris/releases/latest)**

To keep your settings, stats and rare blocks, copy `BMR.ini` and `BMR_finds.txt` into the folder with `IrisMacro.ahk` before you open it.

**Still want to use BMR?** It won't get any more updates, but you can download the last version, 2.4, [here](https://github.com/MelonKing65/BMR/releases/tag/1.4.2). All older ones are on the [releases page](https://github.com/MelonKing65/BMR/releases). The guide below is for BMR.

---

<p align="center">
  <img src="bmr_icon.png" width="128" alt="BMR logo">
</p>

<h1 align="center">BMR</h1>

<p align="center">
  A farming macro for the Roblox game <b>Block Mayhem</b>, with Discord alerts.
</p>

<p align="center">
  <a href="../../releases/latest"><b>Download the latest version</b></a>
</p>

---

## What it does

- **Collects blocks** on repeat, at a speed you choose.
- **Discord alerts** for biome changes, rare blocks and rare crates, sent to your own webhook. You pick which ones ping you.
- **Crate shop trips** at every restock (XX:X0). It walks to the shop, checks all six crates, buys the types you picked with gems and claims your workers.
- **Santa's presents**: walks to Santa's pile and opens the free present whenever it is ready, then sends a picture of the reward to Discord with its number, rarity and name. It never spends Robux.
- **Milestones**: jumps or walks studs while collecting, places and picks up blocks, and dies in Hell for the long milestone quests. Each has its own switch in the Milestones tab.
- **Milestone progress page**: every hour a picture on Discord with a progress bar for each milestone BMR works on, what you gained and about how long it will take.
- **Rejoins** your server if Roblox closes or disconnects.
- **Clips rare finds** with Medal or OBS and puts the video in the Discord message.
- **Stats** for runtime, cycles, rare blocks, crates bought and biomes found, with a list of the rare blocks you found in each biome.

You can switch collecting, crate trips, Santa's presents and rejoining on or off separately.

## What you need

- Windows
- [AutoHotkey **v1.1**](https://www.autohotkey.com/) (not v2, BMR won't run on it)
- Roblox in fullscreen, with Windows display scaling at 100%
- A 2560 x 1440 or 1920 x 1080 screen. You can enter another size under **Setup**.
- Optional: Medal or OBS, for clips

## Install

1. Install AutoHotkey v1.1.
2. Download `BMR.zip` from the [latest release](../../releases/latest). Don't use the green **Code** button: that copy doesn't include `ffmpeg.exe`, which clips need.
3. Unzip the whole folder. Don't run BMR from inside the zip.
4. Double-click `BMR.ahk`.

## First setup

A tutorial opens the first time you start BMR and explains every tab. You can open it again with the **?** button at the top right. In short:

1. **Setup:** choose your screen size and press **Apply**.
2. **Webhook:** paste your Discord webhook and press **Send test message**.
3. **Webhook:** fill in your Roblox **display name** (not your @username), so BMR knows which finds are yours.
4. **Alerts:** choose which biomes ping you.
5. **Crates:** pick the crates to buy, if you want it to buy any.
6. **Rejoin:** paste your server link, if you want it to rejoin.
7. **Clips:** choose Medal or OBS and follow the steps shown there.

**Make sure your mouse sensitivity is set to 1 in Roblox before you start collecting.**

Use your own private server. Other players can block the way to the shop.

## Keys

| Key | What it does |
| --- | --- |
| F1 | Start |
| F2 | Pause |
| F3 | Stop |
| F4 | Start the rare block replay test |

## Something not working?

The **Tests** tab can check screen reading, crate detection and the walk to the shop. Reports are saved next to `BMR.ahk`.

When you ask for help, send the report from the test that failed.

> **Never share `BMR.ini`.** It holds your Discord webhook and server link.

## Updating

Stop and close BMR, then unzip the new version over your old folder and replace the files. Your settings are kept in `BMR.ini`.

## Good to know

- Macros can be against a game's rules. Use BMR at your own risk.
- BMR is a fan project. It isn't made or endorsed by Roblox or the creators of Block Mayhem.

## Credits

- **Melon**: owner
- **Comedic Chicken**: contributor
- **Claude**: AI assistant
- Clips use [FFmpeg](https://ffmpeg.org) (GPL v3), from the [gyan.dev builds](https://www.gyan.dev/ffmpeg/builds/)
