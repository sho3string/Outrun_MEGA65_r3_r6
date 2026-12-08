# Out Run — for MEGA65

**Out Run** is Sega's 1986 arcade driving game. You race a Ferrari Testarossa convertible across branching stages against the clock, choosing your route at each fork and your music on the car radio.

This project is a **MEGA65 port of Jotego's [jtoutrun](https://github.com/jotego/jtcores/tree/master/cores/outrun) FPGA core** (part of JTCORES). The game logic comes unchanged from jtoutrun. The MEGA65 side adds:

- the memory layout across BRAM and HyperRAM
- the ROM loading
- the controls, including mouse and paddle steering
- the on-screen menu and DIP switches

The core uses [MiSTer2MEGA65](https://github.com/sy2002/MiSTer2MEGA65) and [QNICE-FPGA](https://github.com/sy2002/QNICE-FPGA) for MEGA65 integration, SD-card ROM loading, configuration and the on-screen menu.

## Credits

- **Jotego (Jose Tejada) and JTCORES contributors**: the jtoutrun core, JTFRAME, JT51 (YM2151) and the other reusable FPGA components used by this project.
- **Jorge Cwik (ijor)**: FX68K, the cycle-accurate 68000 core used for both CPUs.
- **Daniel Wallner and contributors**: T80 Z80 CPU core.
- **sy2002, MJoergen and the MiSTer2MEGA65 contributors**: MEGA65 framework and related integration.
- **sy2002 and the C64 for MEGA65 team**: the Atari CX30 paddle measurement, taken from [C64MEGA65](https://github.com/MJoergen/C64MEGA65).
- **Sega**: the original Out Run arcade game.

This is an unofficial port, not an official Sega release.

## How to install the core

### 1. Obtain the original MAME ROMs

Supply your own **Out Run (sitdown/upright, Rev B)** MAME ROM set, `outrun.zip`. **ROMs are not included in this repository.**

The conversion scripts read these files directly from `outrun.zip`; you do **not** need to extract the ZIP first:

| Region | ROM files |
|---|---|
| Main CPU | `epr-10380b.133`, `epr-10381b.132`, `epr-10382b.118`, `epr-10383b.117` |
| Sub CPU | `epr-10327a.76`, `epr-10328a.75`, `epr-10329a.58`, `epr-10330a.57` |
| Sound CPU | `epr-10187.88` |
| PCM samples | `opr-10188.71`, `opr-10189.70`, `opr-10190.69`, `opr-10191.68`, `opr-10192.67`, `opr-10193.66` |
| Tiles | `opr-10230.104`, `opr-10231.103`, `opr-10232.102`, `opr-10266.101`, `opr-10267.100`, `opr-10268.99` |
| Sprites | `mpr-10371.9` … `mpr-10378.16` (8 files) |
| Road | `opr-10185.11`, `opr-10186.47` |

Every file is checked against its MAME CRC32. The conversion stops if a file is missing or does not match, so a wrong or bad ROM set is caught before it reaches the MEGA65.

### 2. Generate the MEGA65 ROM images

Out Run's ROMs have to be interleaved and split into one file per memory region before the core can load them. Three conversion scripts are provided, and all three produce identical files:

- `outrun.ps1`: Windows PowerShell
- `outrun.sh`: Linux/macOS Bash
- `outrun_roms.py`: Python

The conversion follows Jotego's MiSTer MRA for this set. That includes his **gear-indicator patch** to the main program, which the core's **Gear indicator** option needs. To build the unpatched program instead, use `-NoGearPatch` (PowerShell) or `--no-gear-patch` (Bash, Python).

#### Windows / PowerShell

Place `outrun.ps1` and `outrun.zip` in the project directory and run:

```powershell
.\outrun.ps1
```

If Windows displays a warning because the script was downloaded from the Internet, unblock it first:

```powershell
Unblock-File .\outrun.ps1
```

If script execution is disabled on your system, run it once with:

```powershell
powershell -ExecutionPolicy Bypass -File .\outrun.ps1
```

The script works with Windows PowerShell 5.1 and PowerShell 7, with no extra modules.

#### Linux / macOS

Place `outrun.sh` and `outrun.zip` in the project directory. Make the script executable if necessary:

```bash
chmod +x outrun.sh
```

Then run:

```bash
./outrun.sh
```

The Bash version requires `bash` and `perl`, including the `IO::Uncompress::Unzip` and `Compress::Raw::Zlib` modules (both are part of a standard Perl installation).

#### Python

```bash
python3 outrun_roms.py outrun.zip
```

The Python script requires Python 3 and uses only standard-library modules. It also writes `outrun_full_jtframe.rom`, the complete MiSTer-style image. That file is only for reference and is not needed on the SD card.

#### Options

| | PowerShell | Bash | Python |
|---|---|---|---|
| ZIP file (default `outrun.zip`) | first argument | first argument | first argument |
| Output directory (default `arcade/outrun`) | `-Out <dir>` | `-o <dir>` | second argument |
| Leave out the gear patch | `-NoGearPatch` | `--no-gear-patch` | `--no-gear-patch` |

### 3. Generated ROM files

By default, the scripts create the directory:

```text
arcade/outrun
```

The expected files, with the gear patch applied, are:

| File | Size (bytes) | CRC32 | Contents |
|---|---:|---|---|
| `outrun_main.rom` | 262144 | `59EDF500` | Main 68000 program |
| `outrun_sub.rom` | 262144 | `5C594A27` | Sub 68000 program |
| `outrun_snd.rom` | 65536 | `B87AE663` | Z80 sound program |
| `outrun_pcm.rom` | 393216 | `E3EFB54F` | Sega PCM samples |
| `outrun_tiles.rom` | 262144 | `DB3DF324` | Text and background tiles |
| `outrun_sprites.rom` | 1048576 | `14827157` | Sprites |
| `outrun_road0.rom` | 32768 | `C79BD716` | Road graphics |
| `outrun_road1.rom` | 32768 | `C79BD716` | Road graphics |
| `orcfg` | 107 | — | On-screen menu settings |

Without the gear patch, `outrun_main.rom` has CRC32 `0FB71D67`; the other files are unchanged.

`orcfg` stores your menu settings. The scripts only create it if it does not exist yet, so your saved settings are kept when you run them again. It must be exactly the size the core expects. If you update the core and the menu has changed, the scripts warn you about the old file. Delete it and run the script again; your settings then go back to the defaults once.

### 4. Copy the ROMs to the MEGA65 SD card

Copy the generated files into this directory on your MEGA65 SD card:

```text
/arcade/outrun/
```

Your SD-card directory should look like this:

```text
/arcade/outrun/
    outrun_main.rom
    outrun_sub.rom
    outrun_snd.rom
    outrun_pcm.rom
    outrun_tiles.rom
    outrun_sprites.rom
    outrun_road0.rom
    outrun_road1.rom
    orcfg
```

Both the bottom SD card slot and rear SD card slot can be used. As with other MEGA65 cores, the rear SD card takes precedence when both are present.

### 5. Install the MEGA65 core

Install the Out Run `.cor` file using the standard MEGA65 core installation procedure. Use the version built for your MEGA65 hardware revision (R3/R3A, R4, R5 or R6).

### 6. Start the game

Launch the core with the ROM files present in `/arcade/outrun/`. The ROMs (about 2.3 MB) take a little while to load from the SD card; a loading screen shows the progress. Press **HELP** to open the MiSTer2MEGA65 on-screen menu for controls, display options and the original arcade DIP switches.

## Game setup

### Controls

Out Run needs steering, gas, brake and a two-speed gear shift. Steering mode is selected under **Steering** in the on-screen menu:

| Steering mode | Steering | Gas | Brake | Gear |
|---|---|---|---|---|
| Joystick (default) | Port 1 left/right (full lock) | Fire | POTX button | POTY button |
| Paddle (port 2) | Paddle POTX | Paddle button 1 | Paddle button 2 | `C` (POT buttons are not read in paddle mode) |
| Mouse (port 1) | Amiga mouse left/right | Left button | Right button | Push mouse forward = high, pull back = low |
| Single fire | Port 1 left/right (full lock) | Fire | Joystick down | Joystick up (each push switches gear) |

In mouse mode, port 1's direction lines carry the mouse signals, so they are not read as a joystick.

**Single fire** is for one-button joysticks and follows the Amiga AGA version of Out Run. In this mode the gear always toggles, whatever **Gear: toggle** is set to, so each push of up (or `C`, or the POTY button) switches between low and high gear. The POT buttons still work, so on a two-button joystick whose second button is on pin 9 (POTY) that button also changes gear. Pushing a diagonal while steering also brakes (down) or changes gear (up), as in the Amiga version.

| Game action | Keyboard |
|---|---|
| Steer | Cursor left / right |
| Gas | `Z` |
| Brake | `X` |
| Gear (hold for low gear) | `C` |
| Player 1 start | `1` |
| Coin 1 / Coin 2 | `5` / `6` |
| Service | `9` |
| Pause | `Caps Lock` |

The keyboard works in every steering mode. The Steering menu also offers these options:

- **POT button polarity**: High active / Low active, to suit your joystick or mouse.
- **Swap POT X and Y**: exchanges the brake and gear buttons.

The **Paddle & mouse** menu sets:

- **Paddle type**: Commodore (470 kΩ, default) or Atari CX30 (1 MΩ). The two paddles are wired the same but use different potentiometers, so the core cannot tell them apart; pick the one you have. With Commodore selected, only about a third of an Atari paddle's rotation does anything. In Atari mode the core measures the paddle twice as long and halves the result, which doubles the usable part of the rotation. This measurement comes from the C64 core for MEGA65 (MJoergen/C64MEGA65 issue #193).
- **Paddle sensitivity**: how much of the paddle's turn reaches full lock. Low uses the whole turn, Medium three quarters, High half and Very high three eighths.
- **Mouse sensitivity**: Very low to Very high. This sets how far you move the mouse to reach full lock. The gear-stick distance scales the same way.

**Flip joystick ports** (main menu) swaps port 1 and port 2 for joysticks, paddles and the mouse, as in the C64 core. For example, a paddle in port 1 then works as the port 2 paddle.

**Gear: toggle** (main menu) makes each press of the gear button switch gears, instead of holding it for low gear. It is ignored in mouse mode, where the mouse movement sets the gear. **Gear indicator** shows the current gear on screen; it needs the gear patch, which the conversion scripts apply by default.

Paddle steering has not yet been tested on real hardware.

### DIP switches

The on-screen menu exposes Out Run's original DIP switches:

| Setting | Options |
|---|---|
| Coin A | 1 Coin 1 Credit, 1 Coin 2 Credits, 1 Coin 3 Credits, 2 Coins 1 Credit, 3 Coins 1 Credit, Free Play |
| Cabinet | Mini Up / Up Cockpit / Moving |
| Difficulty | Easy / Normal / Hard / Hardest |
| Time Adjust | Easy / Normal / Hard / Hardest |
| Demo sounds | Off / On |

Difficulty and Time Adjust take effect from the next game you start. Test mode (`9`) shows the DIP settings the game is reading.

### Video and audio

The game uses a **horizontal** screen layout. The MEGA65 framework provides HDMI and analogue video configuration through the on-screen menu, including options for compatible 15 kHz CRT displays.

Audio is generated by a **YM2151** (music) and the **Sega PCM** sample chip (voices, effects and drums), as on the original board.

## Technical notes

The original board's graphics and sample ROMs do not all fit in the MEGA65's FPGA block RAM:

- The CPU programs, tiles and road graphics stay in block RAM.
- The PCM samples and sprites are loaded into HyperRAM, read through small caches.
- Sprites are drawn through a line/frame buffer that is also in HyperRAM.

The core runs at about 50 MHz, as Jotego's MiSTer version does when it uses its line/frame buffer.

## Upstream projects and components

- [JTCORES / JTFRAME — Jotego](https://github.com/jotego/jtcores) (jtoutrun, JTFRAME, JT51)
- [FX68K — ijor](https://github.com/ijor/fx68k)
- [MiSTer2MEGA65](https://github.com/sy2002/MiSTer2MEGA65)
- [QNICE-FPGA](https://github.com/sy2002/QNICE-FPGA)

Individual source files retain their respective copyright notices and licences; consult the repository's licence information.

## Status and issue reports

This README describes the **Out Run (sitdown/upright, Rev B)** (`outrun`) ROM set. Other sets (Rev A, Japanese, deluxe, Turbo Out Run) are not documented as supported here.

For problems with this MEGA65 port, report the MEGA65 revision, ROM set, steering mode, observed behaviour and reproduction steps to this project's issue tracker. Please do not report MEGA65-specific problems to Jotego or the other upstream projects unless the issue is also reproducible in their own cores.
