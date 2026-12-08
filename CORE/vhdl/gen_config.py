#!/usr/bin/env python3
"""Generate CORE/vhdl/config.vhd for the Out Run M2M port and cross-check the
menu line numbers against the C_MENU_* constants in globals.vhd."""
import re, sys

template, globals_vhd, out = sys.argv[1:4]

# (text, groups expression, globals constant expected at this index or None)
M = []
def add(text, grp, const=None): M.append((text, grp, const))
LINE = ("", "OPTM_G_LINE")
def line(): add(*LINE)
def back(): add(" Back to main menu", "OPTM_G_CLOSE + OPTM_G_SUBMENU")

add(" Out Run", "OPTM_G_TEXT + OPTM_G_HEADLINE")
line()
add(" HDMI: CRT emulation", "OPTM_G_CRT + OPTM_G_SINGLESEL + OPTM_G_START", "C_MENU_CRT_EMULATION")
add(" HDMI: %s", "OPTM_G_SUBMENU")
add(" HDMI Settings", "OPTM_G_HEADLINE")
line()
add(" 720p 50 Hz 16:9",  "OPTM_G_HDMI", "C_MENU_HDMI_16_9_50")
add(" 720p 60 Hz 16:9",  "OPTM_G_HDMI + OPTM_G_STDSEL", "C_MENU_HDMI_16_9_60")
add(" 576p 50 Hz 4:3",   "OPTM_G_HDMI", "C_MENU_HDMI_4_3_50")
add(" 576p 50 Hz 5:4",   "OPTM_G_HDMI", "C_MENU_HDMI_5_4_50")
add(" 640x480 60 Hz",    "OPTM_G_HDMI", "C_MENU_HDMI_640_60")
add(" 720x480 59.94 Hz", "OPTM_G_HDMI", "C_MENU_HDMI_720_5994")
add(" 800x600 60 Hz",    "OPTM_G_HDMI", "C_MENU_SVGA_800_60")
line(); back()
add(" VGA: %s", "OPTM_G_SUBMENU")
add(" VGA Display Mode", "OPTM_G_HEADLINE")
line()
add(" Standard", "OPTM_G_VGA_MODES + OPTM_G_STDSEL", "C_MENU_VGA_STD")
line()
add(" Retro 15 kHz mode", "OPTM_G_TEXT")
line()
add(" 15 kHz with HS/VS", "OPTM_G_VGA_MODES", "C_MENU_VGA_15KHZHSVS")
add(" 15 kHz with CSYNC", "OPTM_G_VGA_MODES", "C_MENU_VGA_15KHZCS")
line(); back()
add(" Audio improvements", "OPTM_G_AUDIO + OPTM_G_SINGLESEL", "C_MENU_IMPROVE_AUDIO")
line()
add(" Steering: %s", "OPTM_G_SUBMENU")
add(" Steering", "OPTM_G_HEADLINE")
line()
add(" Joystick", "OPTM_G_STEER + OPTM_G_STDSEL", "C_MENU_STEER_JOY")
add(" Paddle (port 2)", "OPTM_G_STEER", "C_MENU_STEER_PADDLE")
add(" Mouse (port 1)", "OPTM_G_STEER", "C_MENU_STEER_MOUSE")
add(" Single fire", "OPTM_G_STEER", "C_MENU_STEER_1FIRE")
line()
add(" POT button polarity", "OPTM_G_TEXT + OPTM_G_HEADLINE")
line()
add(" High active", "OPTM_G_POTPOL + OPTM_G_STDSEL", "C_MENU_POTPOL_HIGH")
add(" Low active",  "OPTM_G_POTPOL", "C_MENU_POTPOL_LOW")
add(" Swap POT X and Y", "OPTM_G_POTSWAP + OPTM_G_SINGLESEL", "C_MENU_POT_SWAP")
line(); back()
add(" Paddle & mouse", "OPTM_G_SUBMENU")
add(" Paddle type", "OPTM_G_HEADLINE")
line()
add(" Commodore",  "OPTM_G_PADTYPE + OPTM_G_STDSEL", "C_MENU_PADDLE_C64")
add(" Atari CX30", "OPTM_G_PADTYPE", "C_MENU_PADDLE_ATARI")
line()
add(" Paddle sensitivity", "OPTM_G_TEXT + OPTM_G_HEADLINE")
line()
add(" Low (full turn)", "OPTM_G_PSENS", "C_MENU_PSENS_LOW")
add(" Medium",          "OPTM_G_PSENS + OPTM_G_STDSEL", "C_MENU_PSENS_MED")
add(" High",            "OPTM_G_PSENS", "C_MENU_PSENS_HIGH")
add(" Very high",       "OPTM_G_PSENS", "C_MENU_PSENS_VHIGH")
line()
add(" Mouse sensitivity", "OPTM_G_TEXT + OPTM_G_HEADLINE")
line()
add(" Very low",  "OPTM_G_MSENS", "C_MENU_MSENS_VLOW")
add(" Low",       "OPTM_G_MSENS", "C_MENU_MSENS_LOW")
add(" Medium",    "OPTM_G_MSENS + OPTM_G_STDSEL", "C_MENU_MSENS_MED")
add(" High",      "OPTM_G_MSENS", "C_MENU_MSENS_HIGH")
add(" Very high", "OPTM_G_MSENS", "C_MENU_MSENS_VHIGH")
line(); back()
add(" Flip joystick ports", "OPTM_G_FLIPJOY + OPTM_G_SINGLESEL", "C_MENU_FLIP_JOYS")
add(" Coin A: %s", "OPTM_G_SUBMENU")
add(" Coin A", "OPTM_G_HEADLINE")
line()
add(" 1 Coin 1 Credit",  "OPTM_G_COIN + OPTM_G_STDSEL", "C_MENU_COIN_1C1C")
add(" 1 Coin 2 Credits", "OPTM_G_COIN", "C_MENU_COIN_1C2C")
add(" 1 Coin 3 Credits", "OPTM_G_COIN", "C_MENU_COIN_1C3C")
add(" 2 Coins 1 Credit", "OPTM_G_COIN", "C_MENU_COIN_2C1C")
add(" 3 Coins 1 Credit", "OPTM_G_COIN", "C_MENU_COIN_3C1C")
add(" Free Play",        "OPTM_G_COIN", "C_MENU_COIN_FREE")
line(); back()
add(" Cabinet: %s", "OPTM_G_SUBMENU")
add(" Cabinet", "OPTM_G_HEADLINE")
line()
add(" Mini Up",    "OPTM_G_CAB + OPTM_G_STDSEL", "C_MENU_CAB_MINI")
add(" Up Cockpit", "OPTM_G_CAB", "C_MENU_CAB_COCKPIT")
add(" Moving",     "OPTM_G_CAB", "C_MENU_CAB_MOVING")
line(); back()
add(" Difficulty: %s", "OPTM_G_SUBMENU")
add(" Difficulty", "OPTM_G_HEADLINE")
line()
add(" Easy",    "OPTM_G_DIFF", "C_MENU_DIFF_EASY")
add(" Normal",  "OPTM_G_DIFF + OPTM_G_STDSEL", "C_MENU_DIFF_NORMAL")
add(" Hard",    "OPTM_G_DIFF", "C_MENU_DIFF_HARD")
add(" Hardest", "OPTM_G_DIFF", "C_MENU_DIFF_HARDEST")
line(); back()
add(" Time: %s", "OPTM_G_SUBMENU")
add(" Time Adjust", "OPTM_G_HEADLINE")
line()
add(" Easy",    "OPTM_G_TIME", "C_MENU_TIME_EASY")
add(" Normal",  "OPTM_G_TIME + OPTM_G_STDSEL", "C_MENU_TIME_NORMAL")
add(" Hard",    "OPTM_G_TIME", "C_MENU_TIME_HARD")
add(" Hardest", "OPTM_G_TIME", "C_MENU_TIME_HARDEST")
line(); back()
add(" Demo sounds",    "OPTM_G_DEMO + OPTM_G_SINGLESEL + OPTM_G_STDSEL", "C_MENU_DEMO_SOUNDS")
add(" Gear: toggle",   "OPTM_G_GEART + OPTM_G_SINGLESEL", "C_MENU_GEAR_TOGGLE")
add(" Gear indicator", "OPTM_G_GEARI + OPTM_G_SINGLESEL", "C_MENU_GEAR_SHOW")
line()
add(" Close Menu", "OPTM_G_CLOSE")

GROUPS = ["CRT", "HDMI", "VGA_MODES", "AUDIO", "STEER", "POTPOL", "COIN", "CAB",
          "DIFF", "TIME", "DEMO", "GEART", "GEARI", "MSENS", "POTSWAP", "PADTYPE", "FLIPJOY", "PSENS"]

# ---- checks against globals.vhd
g = open(globals_vhd).read()
if "--renumber" in sys.argv:
    # rewrite the values of the C_MENU_* constants to their menu position
    pos = {c: i for i, (_, _, c) in enumerate(M) if c}
    def fix(m):
        name = m.group(2)
        if name not in pos:
            return m.group(0)
        return f"{m.group(1)}{pos[name]}"
    g = re.sub(r"(constant\s+(C_MENU_\w+)\s*:\s*natural\s*:=\s*)\d+", fix, g)
    open(globals_vhd, "w").write(g)
consts = {k: int(v) for k, v in re.findall(r"constant\s+(C_MENU_\w+)\s*:\s*natural\s*:=\s*(\d+)", g)}
errs = []
for i, (t, grp, c) in enumerate(M):
    if c and consts.get(c) != i:
        errs.append(f"{c}: globals={consts.get(c)} menu={i} '{t}'")
used = {c for _, _, c in M if c}
for c in consts:
    if c not in used: errs.append(f"{c} defined in globals.vhd but not in menu")
if errs: sys.exit("\n".join(errs))

# ---- menu geometry: main-level lines vs. submenu bodies
main_lines, sub_max, in_sub, cur = 0, 0, False, 0
for t, grp, c in M:
    if "OPTM_G_SUBMENU" in grp and "CLOSE" not in grp and not in_sub:
        in_sub, cur = True, 0; main_lines += 1; continue
    if in_sub:
        cur += 1
        if "OPTM_G_CLOSE + OPTM_G_SUBMENU" in grp:
            in_sub = False; sub_max = max(sub_max, cur)
        continue
    main_lines += 1
dy = max(main_lines, sub_max)
longest = max(len(t) for t, _, _ in M)
# %s expansions: longest option text that can be substituted
dx = max(longest, len(" Steering: Paddle (port 2)"), len(" HDMI: 720x480 59.94 Hz"),
         len(" Coin A: 1 Coin 3 Credits")) + 1

items = []
for i, (t, grp, c) in enumerate(M):
    s = (f'           "{t}\\n"').ljust(42)
    sep = ";" if i == len(M) - 1 else " &"
    items.append(f"{s}{sep}  -- {i:2d}")
grps = []
for i, (t, grp, c) in enumerate(M):
    sep = "" if i == len(M) - 1 else ","
    grps.append(f"   {(grp + sep).ljust(58)} -- {i:2d} {t.strip()}")

gconsts = "\n".join(f"constant OPTM_G_{n.ljust(12)}: integer := {k+1};" for k, n in enumerate(GROUPS))

menu = f"""-- Size of menu and menu items
-- CAUTION: 1. End each line (also the last one) with a \\n and make sure empty lines / separator lines are only consisting of a "\\n"
--          2. Start each line that contains an actual menu item (multi- or single-select) with a Space character.
-- This section is generated by gen_config.py, which also checks the line numbers against the C_MENU_* constants in globals.vhd
constant OPTM_SIZE         : natural := {len(M)};

-- Net size of the Options menu on the screen in characters
constant OPTM_DX           : natural := {dx};
constant OPTM_DY           : natural := {dy};

constant OPTM_ITEMS        : string :=
{chr(10).join(items)}

--------------------------------------------------------------------------------------------------------------------
-- Menu groups
--------------------------------------------------------------------------------------------------------------------

{gconsts}

-- !!! DO NOT TOUCH !!!
type OPTM_GTYPE is array (0 to OPTM_SIZE - 1) of integer range 0 to 2**OPTM_GTC- 1;

constant OPTM_GROUPS : OPTM_GTYPE := (
{chr(10).join(grps)}
);
"""

t = open(template).read()
# replace from "-- Size of menu and menu items" (first occurrence after OPTM_S_SAVING) up to the CAUTION tail
start = t.index("-- Size of menu and menu items")
end = t.index("--------------------------------------------------------------------------------------------------------------------\n-- !!! CAUTION: M2M FRAMEWORK CODE")
t = t[:start] + menu + "\n" + t[end:]
open(out, "w").write(t)
print(f"OPTM_SIZE={len(M)} OPTM_DX={dx} OPTM_DY={dy} (main lines {main_lines}, largest submenu {sub_max})")
