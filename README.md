# MP Selector

![An MPC Sample showing MP Selector, next to a microSD card labelled "One card, many firmwares"](docs/hero.png)

Keep your favorite sampler mods and apps on one microSD card. Turn the dial on your Akai MPC Sample to pick what runs next. It starts from the card. Nothing is flashed.

By [Phil Woolley](https://philwoolley.com/mpselector/). Try the dial in your browser at [philwoolley.com/mpselector](https://philwoolley.com/mpselector/).

The whole thing on one page: [quick guide](docs/guide.png).

## Download

**[Download MP-Selector-1.4.0.zip](https://github.com/fomoPhil/mpselector/releases/latest/download/MP-Selector-1.4.0.zip)**

Tested on MPC Sample firmware **1.4.0.8**. The checksum is on the [release page](https://github.com/fomoPhil/mpselector/releases/latest).

The download opens with two covers, **Akai** and [**MP DOOM**](https://philwoolley.com/mpdoom). You [add the rest](#add-firmware).

## Set up your card

You need a spare microSD card (exFAT). The card can have any name.

1. **Copy the files.** Unzip the download. Open `SD Card Files`. Copy the three things inside onto your card: `autorun.sh`, `autorun` and `firmware`.
2. **Turn on Developer Mode.** Save your beat first. On your MPC, hold **Shift** and press **Pad 8**. Find **Dev Enhancements (Beta)**. Turn on **Developer Mode**.
3. **Start Cover Flow.** Eject the card and put it in your MPC. The MPC asks to run the script. Press the left button, **Yes**.

<img src="docs/screen-stock-prompt.png" width="320" alt="The MPC asking whether to run the autorun script on your card, with Yes on the left and No on the right">

The prompt shows your own card's name.

## Use it

![Cover Flow on the MPC screen, stepping through nine covers](docs/cover-flow.gif)

These nine covers are on Phil's own demo card. Your MPC shows what is on your card.

![The three buttons above the screen and the dial, with what each one does](docs/controls.png)

| Control | What it does |
| --- | --- |
| Dial, turn | Browse the covers |
| Dial, press | Open the cover |
| Left button | **Library**, a list. Press again for **Covers** |
| Middle button | **Favorites**. Press again for **All mods** |
| Right button | **Star** or **Unstar** the cover |
| Power, tap | Shut down. Right button is **Yes**. Left button is **No** |

The cover turns while the firmware opens. The slowest ones take about 25 seconds.

<img src="docs/opening.gif" width="320" alt="The MP DOOM cover turning on the MPC screen, with the word Opening under it">

Your stars are saved when you open a cover or shut down.

<img src="docs/screen-library.png" width="320" alt="Library view, a list of what is on the card">

## Update MP Selector

Unzip the new download. From `SD Card Files`, copy `autorun.sh` and `autorun` onto your card and replace the old ones. Leave your `firmware` folder alone, or you lose what you added.

Coming from 1.3.1 or older? To get MP DOOM too, copy the `MP DOOM` folder from the download's `firmware` folder into yours.

## Go back to the Akai sampler

Choose **Akai** and press the dial. This opens the Akai sampler that is on your MPC. Phil tested it on 1.4.0.8.

If Akai asks to run the card script again, press the right button, **No**. That keeps you in Akai.

<img src="docs/screen-stock.png" width="320" alt="The Akai sampler's Trim screen after leaving Cover Flow">

You can also shut down, take the card out and turn the MPC back on.

## Add firmware

1. Download a firmware from its maker.
2. Copy the ZIP into the `firmware` folder on your card.

You do not need to unzip it. The next time MP Selector starts, it adds the firmware, deletes the ZIP and opens Cover Flow. The screen shows how much is done and how long is left. Most take under half a minute. Keep the card in until it is done.

**To update a firmware,** copy in the newer ZIP. It goes over the old one, and files you saved there stay.

**To remove one,** delete its folder from `firmware`.

If a ZIP cannot be added, Cover Flow says why and moves it to `firmware/Not added`.

An unzipped folder works too. Drag it into `firmware` as it is. Its name is what the MPC shows, and you can rename it.

### Tested firmware

Each one opened on an MPC Sample with Akai 1.4.0.8, from its maker’s own download.

| Firmware | Version | What it is |
| --- | --- | --- |
| [MP DOOM](https://philwoolley.com/mpdoom) | 1.0.5 | DOOM on the pads. Comes with MP Selector. |
| [SampQOL OS](https://github.com/snarebes/SampQOL-OS) | 0.5.2 | Adds 16 drum tracks, a step sequencer and a mixer to the Akai sampler. |
| [Melodee](https://github.com/keremimo/melodee-sample/releases) | 1.1.0 | A 16-track groovebox with instruments and song mode. |
| [MPC Simple](https://mpcsimple.com) | 1.0 Beta 18 | The classic MPC workflow, with stem splitting. |
| [MPC 600 S](https://github.com/LA-2500/MPC-600-S) | 2.3C | An MPC 3000-style sampler and sequencer. |
| [DFOS](https://getdfos.com) | 0.1.105 Beta | A 16-track system with a grid editor and full mixer. |
| [DSB](https://hsdsb.app/) | 1.1 Beta | A workstation for chopping loops and arranging. |
| [Rhythmer OS](https://jazzyrhythmer.github.io/mpc-sample) | 0.5.0 | A groovebox with synths, 36 drum kits and break chopping. |
| [hdslaveOS](https://github.com/hdslave/hdslaveOS) | 1.1.0 | Melodee with hdslave’s own synths and drum machines. |
| [SamplOS](https://github.com/AldanisVigo/SamplOS-Releases) | 0.1.0 beta 157 | A sampler, sequencer and mixer that also loads MP3s. |
| [0DDFORM](https://0ddform.com/mpc) | 1.0 beta | Adds a drum grid and piano roll to the Akai sampler. |
| [MINIMOD](https://github.com/ioma8/mpc-minimod) | 0.12.0 | Adds a bass synth and live looper to the Akai sampler. |
| [ArpeggiGator](https://github.com/OSCILLUNE/ArpeggiGator) | 0.1.3 | Adds arpeggios and one-pad chords to 16 Levels. |
| [EMUPLER](https://github.com/OSCILLUNE/emupler) | 0.2.0 | Retro games and a media player. |
| [MPCTRACKER](https://github.com/jeffwebb-to/mpc-sample-tracker) | 0.1.1 | An eight-track pattern tracker. |
| [EPICYCLE](https://github.com/tubedigga/EPICYCLE) | 0.3.16 | Loops made by bouncing balls. |
| [Beat-Train](https://github.com/drose030/beat-train-mpc-sample) | 1.6 | A drum rhythm game. Bring your own songs. |
| [MPC Drilla](https://github.com/zwarag/mpc-drilla) | 0.7.0 | 31 finger drumming lessons. |
| [MPC Furnace](https://github.com/garrettjwilke/mpc-furnace) | 1.0.0 | The Furnace music tracker. |
| [MPC Gen1Recomp](https://github.com/garrettjwilke/mpc-gen1recomp) | 1.0.1 | Pokémon Red, Blue and Yellow. Bring your own game. |
| [MPC TIC-80](https://github.com/garrettjwilke/mpc-tic80) | 1.0.0 | TIC-80 games. |
| [MPC Cave Story](https://github.com/garrettjwilke/mpc-cavestory) | 1.0.0 | Cave Story. Bring your own game files. |
| [MPC Calculator](https://github.com/2wenty2wo/MPC-Calculator) | 0.1.1-beta | A calculator. |
| [SampleTERM](https://github.com/OSCILLUNE/SampleTERM) | 0.2.0 | A terminal on the pads. |

DFOS supports Akai 1.4.0.8 from version 0.2.65. Get the newest one.

These projects belong to their creators. Apart from MP DOOM, MP Selector does not include them or speak for them.

If ArpeggiGator or MINIMOD asks to run the card script again, press the right button, **No**, to stay in it.

### Covers

Every firmware in the list has a cover. If its maker ships one, you see that one. These are the ones that come with MP Selector.

<img src="docs/covers.png" width="502" alt="The twenty covers that come with MP Selector">

For your own cover, put a square PNG or JPG in the `firmware` folder, next to the ZIP or the firmware's folder. Give it the same name, like `Melodee.png`. You can also name it `cover.png` or `cover.jpg` and put it inside the firmware's folder.

A firmware without a picture shows its first letter.

### Needs a card of its own

These cannot open from a menu. Put them on their own card.

- **MPC SXL** and **SYNTHPLE** only start from the top of the card.
- **Am MOD** on Akai 1.4 needs its own installer.
- **GRIDZILLA 1.4** and **Console** install themselves onto the MPC.

### Not on Akai 1.4.0.8 yet

MaiaOS, JIANT FM, KAOSAMPLE and FM-STEP are made for Akai 1.3.0.12. If you add one that changes the Akai app, its cover says "Requires Akai firmware 1.3.0.12" and nothing runs.

Tape Workshop v211 only starts on Akai 1.3.0.12 and 1.4.0.7, so it does not open on 1.4.0.8.

### If one does not open

After a minute with nothing on screen, Cover Flow comes back and says it did not start. Two things to try:

- Put an empty file named `sampleboot.inplace` in the firmware's folder, next to its `autorun.sh`. This is the same file SampleBoot uses.
- Check the firmware's own page for the Akai version it needs.

The [Add Firmware page](https://philwoolley.com/mpselector/add/) tells you whether a ZIP opens on Akai 1.4. It can also set up Melodee and MPC Simple so that quitting them returns to Cover Flow.

### MP Selector Standard

For people who make firmware. It is three rules and one small file in the download you already ship. A firmware that follows it opens from MP Selector as it is, shows how to quit under its title, and comes back to Cover Flow when you quit. Read [the MP Selector Standard](docs/STANDARD.md). Needs MP Selector 1.3.

Is your favorite firmware missing from the list, or does it not come back to Cover Flow? Send that page to its developer.

The older way, a `firmware/<id>/` folder shipped in the release, still works on MP Selector 1.1 or later. See [docs/DEVELOPERS.md](docs/DEVELOPERS.md).

Prefer a terminal? `node importer/cli.mjs <release.zip> <card folder>` does the same thing.

## Make your own cover

This part is for people who are comfortable with shell scripts.

Each cover is a folder inside `firmware` on the card. The folder's name is its ID.

| File | Needed | What it is |
| --- | --- | --- |
| `name` | Yes | The title shown on screen. First line only. |
| `run.sh` | Yes | The script that starts the firmware. |
| `cover.png` or `cover.jpg` | No | The cover art. A square picture. |
| `cover.rgb565` | No | The cover art as raw pixels. 96 × 96, RGB565, little-endian. Exactly 18,432 bytes. |
| `akai` | For a new folder | The Akai firmware versions it runs on, one per line. For example `1.4.0.8`. |
| `caption` | No | One short line under the title. Plain ASCII. |
| `unavailable` | No | One line. The cover shows this message and does not open. |
| `SHA256SUMS` | No | If it is there, every file is checked before the firmware starts. |

When you press the dial, MP Selector copies the folder into memory, because the card cannot run programs. It stops the Akai app and runs `sh ./run.sh <card path> <log file>` as root from that copy. Files whose names start with a dot are not copied. When the script ends, Cover Flow comes back.

**What opens on 1.4.0.8.**

- A download that follows the [MP Selector Standard](docs/STANDARD.md) and lists `1.4.0.8` on its `akai` line.
- Any folder whose `akai` file lists `1.4.0.8`. The full rules are in [docs/DEVELOPERS.md](docs/DEVELOPERS.md).
- Folders named `mp-doom`, `pad-lights`, `melodee` and `mpc-simple`, with or without an `akai` file. `melodee` and `mpc-simple` also need a `SHA256SUMS` file that lists their files.
- A folder whose `akai` file lists only other versions shows "Requires Akai firmware" and the first version it lists. `sampqol` and `gridzilla` show that for 1.3.0.12.
- Any other folder shows "Not verified on Akai firmware 1.4" and stays in Cover Flow.

Version 1.0.1 opens only the four named folders.

## If something goes wrong

- **You see the Akai sampler, not Cover Flow.** Check that your MPC is on 1.4.0.8 and Developer Mode is on. Save your work, then put the card in again.
- **No prompt appears.** Check that `autorun.sh` is at the top of the card, next to `autorun` and `firmware`.
- **Cover Flow shows only Akai and MP DOOM.** That is normal on a new card. See [Add firmware](#add-firmware).

`START HERE.txt` in the download has the same steps.

## Build from source

The selector is a small C program for the MPC's screen, dial and buttons. It builds to a static ARM64 Linux binary with Zig 0.15.2. The exact compiler is recorded in [TOOLCHAIN.json](TOOLCHAIN.json).

```sh
python3 rebuild.py sd-files --zig /path/to/zig
```

This makes a new `sd-files` folder with the same files as `SD Card Files` in the download, apart from MP DOOM. Its source is in its own repo and in the download's `Source` folder. Build on macOS or Linux.

| Folder | What is in it |
| --- | --- |
| `selector/` | Cover Flow, the launcher scripts and the covers |
| `doom/` | Screen and control code shared with [MP DOOM](https://github.com/fomoPhil/mp-doom) |
| `importer/` | The source of the Add Firmware page, `Add Firmware.html`, with its pictures in `importer/art`. Rebuild it with `node importer/build.mjs`. `node importer/watch.mjs` checks each firmware's newest release against it |
| `docs/` | README images and the source of the quick guide |

The source for the compiler runtime and C library is in the `Source` archive inside the release ZIP.

## Quick guide

![One-page guide: download, set up and use MP Selector](docs/guide.png)

## License

MP Selector's code is GPL version 2 or later. See [LICENSE](LICENSE). The built-in Terminus font uses the SIL Open Font License. See [Licenses/Terminus.txt](Licenses/Terminus.txt). Notices for the C library and compiler runtime are in [Licenses/Runtime.txt](Licenses/Runtime.txt).

MP Selector is an independent project. It is not affiliated with Akai Professional.
