----------------------------------------------------------------------------------
-- MiSTer2MEGA65 Framework
--
-- Global constants for the Out Run (jtoutrun) port
--
-- MiSTer2MEGA65 done by sy2002 and MJoergen in 2022 and licensed under GPL v3
----------------------------------------------------------------------------------

library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

library work;
use work.qnice_tools.all;
use work.video_modes_pkg.all;

package globals is

----------------------------------------------------------------------------------------------------------
-- On-Screen-Menu bit positions: these MUST match the line numbers of OPTM_ITEMS in config.vhd
----------------------------------------------------------------------------------------------------------

constant C_MENU_CRT_EMULATION : natural := 2;
constant C_MENU_HDMI_16_9_50  : natural := 6;
constant C_MENU_HDMI_16_9_60  : natural := 7;
constant C_MENU_HDMI_4_3_50   : natural := 8;
constant C_MENU_HDMI_5_4_50   : natural := 9;
constant C_MENU_HDMI_640_60   : natural := 10;
constant C_MENU_HDMI_720_5994 : natural := 11;
constant C_MENU_SVGA_800_60   : natural := 12;

constant C_MENU_VGA_STD       : natural := 18;
constant C_MENU_VGA_15KHZHSVS : natural := 22;
constant C_MENU_VGA_15KHZCS   : natural := 23;

constant C_MENU_IMPROVE_AUDIO : natural := 26;

-- Steering source
constant C_MENU_STEER_JOY     : natural := 31;   -- joystick port 1, digital
constant C_MENU_STEER_PADDLE  : natural := 32;   -- paddle in port 2 (POT X), analog
constant C_MENU_STEER_MOUSE   : natural := 33;   -- Amiga mouse in port 1, analog
constant C_MENU_STEER_1FIRE   : natural := 34;   -- joystick port 1, single fire button (Amiga style)

-- Polarity of the POT X / POT Y lines when used as extra buttons
constant C_MENU_POTPOL_HIGH   : natural := 38;
constant C_MENU_POTPOL_LOW    : natural := 39;
-- Flip joystick ports: port 1 and port 2 change places (joysticks, paddles,
-- mouse); done by the M2M framework, as in the C64 core
constant C_MENU_FLIP_JOYS     : natural := 65;

-- Paddle type (port 2): Commodore 470 kOhm or Atari CX30 1 MOhm potentiometers
constant C_MENU_PADDLE_C64     : natural := 46;
constant C_MENU_PADDLE_ATARI   : natural := 47;
-- Paddle sensitivity: how much of the paddle's turn reaches full lock
constant C_MENU_PSENS_LOW     : natural := 51;
constant C_MENU_PSENS_MED     : natural := 52;
constant C_MENU_PSENS_HIGH    : natural := 53;
constant C_MENU_PSENS_VHIGH   : natural := 54;
constant C_MENU_POT_SWAP      : natural := 40;    -- swap the POT X / POT Y button functions

-- Mouse sensitivity (steering travel to full lock, and gear stick travel)
constant C_MENU_MSENS_VLOW    : natural := 58;
constant C_MENU_MSENS_LOW     : natural := 59;
constant C_MENU_MSENS_MED     : natural := 60;
constant C_MENU_MSENS_HIGH    : natural := 61;
constant C_MENU_MSENS_VHIGH   : natural := 62;

-- Coin A (DIP SWA 1-4). "Free Play" also sets Coin B to 0
constant C_MENU_COIN_1C1C     : natural := 69;
constant C_MENU_COIN_1C2C     : natural := 70;
constant C_MENU_COIN_1C3C     : natural := 71;
constant C_MENU_COIN_2C1C     : natural := 72;
constant C_MENU_COIN_3C1C     : natural := 73;
constant C_MENU_COIN_FREE     : natural := 74;

-- Cabinet (DIP SWB 1-2)
constant C_MENU_CAB_MINI      : natural := 80;
constant C_MENU_CAB_COCKPIT   : natural := 81;
constant C_MENU_CAB_MOVING    : natural := 82;

-- Difficulty (DIP SWB 7-8)
constant C_MENU_DIFF_EASY     : natural := 88;
constant C_MENU_DIFF_NORMAL   : natural := 89;
constant C_MENU_DIFF_HARD     : natural := 90;
constant C_MENU_DIFF_HARDEST  : natural := 91;

-- Time adjust (DIP SWB 5-6)
constant C_MENU_TIME_EASY     : natural := 97;
constant C_MENU_TIME_NORMAL   : natural := 98;
constant C_MENU_TIME_HARD     : natural := 99;
constant C_MENU_TIME_HARDEST  : natural := 100;

-- Single selects
constant C_MENU_DEMO_SOUNDS   : natural := 103;   -- DIP SWB 3
constant C_MENU_GEAR_TOGGLE   : natural := 104;   -- jtoutrun extra DIP bit 16
constant C_MENU_GEAR_SHOW     : natural := 105;   -- jtoutrun extra DIP bit 17

----------------------------------------------------------------------------------------------------------
-- QNICE Firmware
----------------------------------------------------------------------------------------------------------

constant QNICE_FIRMWARE_MONITOR   : string  := "../../../M2M/QNICE/monitor/monitor.rom";    -- debug/development
constant QNICE_FIRMWARE_M2M       : string  := "../../../CORE/m2m-rom/m2m-rom.rom";         -- release

-- Select firmware here
constant QNICE_FIRMWARE           : string  := QNICE_FIRMWARE_M2M;

----------------------------------------------------------------------------------------------------------
-- Clock Speed(s)
--
-- jtoutrun runs everything (game logic, CPUs, sound, video) from one ~50.318 MHz clock:
-- MiSTer uses JTFRAME_PLL6293, i.e. 8 x 6.2898 MHz pixel clock (JTFRAME_MCLK = 50_318_176).
-- clk.vhd generates 100 MHz * 9.875 / 19.625 = 50.318471 MHz (+6 ppm).
----------------------------------------------------------------------------------------------------------

constant CORE_CLK_SPEED       : natural := 50_318_471;

-- System clock speed (crystal that is driving the FPGA) and QNICE clock speed
-- !!! Do not touch !!!
constant BOARD_CLK_SPEED      : natural := 100_000_000;
constant QNICE_CLK_SPEED      : natural := 50_000_000;   -- a change here has dependencies in qnice_globals.vhd

----------------------------------------------------------------------------------------------------------
-- Video Mode
----------------------------------------------------------------------------------------------------------

-- Out Run is 320x224, horizontal. OSM size is the scandoubled size.
constant VGA_DX               : natural := 640;
constant VGA_DY               : natural := 448;
constant FONT_FILE            : string  := "../font/Anikki-16x16-m2m.rom";
constant FONT_DX              : natural := 16;
constant FONT_DY              : natural := 16;

-- Constants for the OSM screen memory
constant CHARS_DX             : natural := VGA_DX / FONT_DX;
constant CHARS_DY             : natural := VGA_DY / FONT_DY;
constant CHAR_MEM_SIZE        : natural := CHARS_DX * CHARS_DY;
constant VRAM_ADDR_WIDTH      : natural := f_log2(CHAR_MEM_SIZE);

----------------------------------------------------------------------------------------------------------
-- HyperRAM memory map (in units of 4kW)
----------------------------------------------------------------------------------------------------------

constant C_HMAP_M2M           : std_logic_vector(15 downto 0) := x"0000";     -- Reserved for the M2M framework
constant C_HMAP_DEMO          : std_logic_vector(15 downto 0) := x"0200";     -- Start address reserved for core

-- Sega PCM samples: outrun_pcm.rom (384 KiB) is auto-loaded here, one byte per 16-bit word,
-- so it occupies 384k words = 96 windows (x"0200" .. x"025F").
-- jtoutrun_m2m.v reads it at word address C_HMAP_PCM * 4096 = 0x200000 (HR_PCM_BASE).
constant C_HMAP_PCM           : std_logic_vector(15 downto 0) := x"0200";
-- Sprites: outrun_sprites.rom (1 MiB) is auto-loaded the same way: 1M words = 256 windows (x"0260" .. x"035F").
-- jtoutrun_m2m.v reads it at word address C_HMAP_OBJ * 4096 = 0x260000 (HR_OBJ_BASE).
constant C_HMAP_OBJ           : std_logic_vector(15 downto 0) := x"0260";

----------------------------------------------------------------------------------------------------------
-- Virtual Drive Management System: not used
----------------------------------------------------------------------------------------------------------

type vd_buf_array is array(natural range <>) of std_logic_vector;
constant C_VDNUM              : natural := 0;
constant C_VD_DEVICE          : std_logic_vector(15 downto 0) := x"EEEE";
constant C_VD_BUFFER          : vd_buf_array := (x"EEEE", x"EEEE");

----------------------------------------------------------------------------------------------------------
-- System for handling simulated cartridges and ROM loaders
----------------------------------------------------------------------------------------------------------

type crtrom_buf_array is array(natural range<>) of std_logic_vector;
constant ENDSTR : character := character'val(0);

-- Cartridges and ROMs can be stored into QNICE devices, HyperRAM and SDRAM
constant C_CRTROMTYPE_DEVICE     : std_logic_vector(15 downto 0) := x"0000";
constant C_CRTROMTYPE_HYPERRAM   : std_logic_vector(15 downto 0) := x"0001";
constant C_CRTROMTYPE_SDRAM      : std_logic_vector(15 downto 0) := x"0002";           -- @TODO/RESERVED for future R4 boards

-- Types of automatically loaded ROMs:
-- If a mandatory file is missing, then the core outputs the missing file and goes fatal
constant C_CRTROMTYPE_MANDATORY  : std_logic_vector(15 downto 0) := x"0003";
constant C_CRTROMTYPE_OPTIONAL   : std_logic_vector(15 downto 0) := x"0004";

-- Manually loadable ROMs and cartridges: not used
constant C_CRTROMS_MAN_NUM       : natural := 0;
constant C_CRTROMS_MAN           : crtrom_buf_array := ( x"EEEE", x"EEEE",
                                                         x"EEEE");                     -- Always finish the array using x"EEEE"

-- Out Run ROM devices (one QNICE device per file, all download-only).
-- Files are produced by outrun_roms.py; multi-byte files are little-endian words.
constant C_DEV_OR_MAIN        : std_logic_vector(15 downto 0) := x"0102";  -- outrun_main.rom    256 KiB
constant C_DEV_OR_SUB         : std_logic_vector(15 downto 0) := x"0103";  -- outrun_sub.rom     256 KiB
constant C_DEV_OR_SND         : std_logic_vector(15 downto 0) := x"0104";  -- outrun_snd.rom      64 KiB
constant C_DEV_OR_TILES       : std_logic_vector(15 downto 0) := x"0105";  -- outrun_tiles.rom   256 KiB
constant C_DEV_OR_ROAD0       : std_logic_vector(15 downto 0) := x"0106";  -- outrun_road0.rom    32 KiB
constant C_DEV_OR_ROAD1       : std_logic_vector(15 downto 0) := x"0107";  -- outrun_road1.rom    32 KiB
-- outrun_pcm.rom (384 KiB) and outrun_sprites.rom (1 MiB) go to HyperRAM, see C_HMAP_PCM and C_HMAP_OBJ

constant C_OR_MAIN_NAME       : string := "/arcade/outrun/outrun_main.rom"  & ENDSTR;
constant C_OR_SUB_NAME        : string := "/arcade/outrun/outrun_sub.rom"   & ENDSTR;
constant C_OR_SND_NAME        : string := "/arcade/outrun/outrun_snd.rom"   & ENDSTR;
constant C_OR_TILES_NAME      : string := "/arcade/outrun/outrun_tiles.rom" & ENDSTR;
constant C_OR_ROAD0_NAME      : string := "/arcade/outrun/outrun_road0.rom" & ENDSTR;
constant C_OR_ROAD1_NAME      : string := "/arcade/outrun/outrun_road1.rom" & ENDSTR;
constant C_OR_PCM_NAME        : string := "/arcade/outrun/outrun_pcm.rom"   & ENDSTR;
constant C_OR_OBJ_NAME        : string := "/arcade/outrun/outrun_sprites.rom" & ENDSTR;

-- Start offsets of each file name within C_CRTROMS_AUTO_NAMES
constant C_OR_MAIN_START      : natural := 0;
constant C_OR_SUB_START       : natural := C_OR_MAIN_START  + C_OR_MAIN_NAME'length;
constant C_OR_SND_START       : natural := C_OR_SUB_START   + C_OR_SUB_NAME'length;
constant C_OR_TILES_START     : natural := C_OR_SND_START   + C_OR_SND_NAME'length;
constant C_OR_ROAD0_START     : natural := C_OR_TILES_START + C_OR_TILES_NAME'length;
constant C_OR_ROAD1_START     : natural := C_OR_ROAD0_START + C_OR_ROAD0_NAME'length;
constant C_OR_PCM_START       : natural := C_OR_ROAD1_START + C_OR_ROAD1_NAME'length;
constant C_OR_OBJ_START       : natural := C_OR_PCM_START   + C_OR_PCM_NAME'length;

constant C_CRTROMS_AUTO_NUM   : natural := 8;
constant C_CRTROMS_AUTO_NAMES : string  := C_OR_MAIN_NAME  &
                                           C_OR_SUB_NAME   &
                                           C_OR_SND_NAME   &
                                           C_OR_TILES_NAME &
                                           C_OR_ROAD0_NAME &
                                           C_OR_ROAD1_NAME &
                                           C_OR_PCM_NAME   &
                                           C_OR_OBJ_NAME   &
                                           ENDSTR;

constant C_CRTROMS_AUTO : crtrom_buf_array := (
   C_CRTROMTYPE_DEVICE, C_DEV_OR_MAIN,  C_CRTROMTYPE_MANDATORY, std_logic_vector(to_unsigned(C_OR_MAIN_START,  16)),
   C_CRTROMTYPE_DEVICE, C_DEV_OR_SUB,   C_CRTROMTYPE_MANDATORY, std_logic_vector(to_unsigned(C_OR_SUB_START,   16)),
   C_CRTROMTYPE_DEVICE, C_DEV_OR_SND,   C_CRTROMTYPE_MANDATORY, std_logic_vector(to_unsigned(C_OR_SND_START,   16)),
   C_CRTROMTYPE_DEVICE, C_DEV_OR_TILES, C_CRTROMTYPE_MANDATORY, std_logic_vector(to_unsigned(C_OR_TILES_START, 16)),
   C_CRTROMTYPE_DEVICE, C_DEV_OR_ROAD0, C_CRTROMTYPE_MANDATORY, std_logic_vector(to_unsigned(C_OR_ROAD0_START, 16)),
   C_CRTROMTYPE_DEVICE, C_DEV_OR_ROAD1, C_CRTROMTYPE_MANDATORY, std_logic_vector(to_unsigned(C_OR_ROAD1_START, 16)),
   C_CRTROMTYPE_HYPERRAM, C_HMAP_PCM,   C_CRTROMTYPE_MANDATORY, std_logic_vector(to_unsigned(C_OR_PCM_START,   16)),
   C_CRTROMTYPE_HYPERRAM, C_HMAP_OBJ,   C_CRTROMTYPE_MANDATORY, std_logic_vector(to_unsigned(C_OR_OBJ_START,   16)),
   x"EEEE");                                                                           -- Always finish the array using x"EEEE"

----------------------------------------------------------------------------------------------------------
-- Audio filters
--
-- If you use audio filters, then you need to copy the correct values from the MiSTer core
-- that you are porting: sys/sys_top.v
----------------------------------------------------------------------------------------------------------

-- Sample values from the C64: @TODO: Adjust to your needs
constant audio_flt_rate : std_logic_vector(31 downto 0) := std_logic_vector(to_signed(7056000, 32));
constant audio_cx       : std_logic_vector(39 downto 0) := std_logic_vector(to_signed(4258969, 40));
constant audio_cx0      : std_logic_vector( 7 downto 0) := std_logic_vector(to_signed(3, 8));
constant audio_cx1      : std_logic_vector( 7 downto 0) := std_logic_vector(to_signed(2, 8));
constant audio_cx2      : std_logic_vector( 7 downto 0) := std_logic_vector(to_signed(1, 8));
constant audio_cy0      : std_logic_vector(23 downto 0) := std_logic_vector(to_signed(-6216759, 24));
constant audio_cy1      : std_logic_vector(23 downto 0) := std_logic_vector(to_signed( 6143386, 24));
constant audio_cy2      : std_logic_vector(23 downto 0) := std_logic_vector(to_signed(-2023767, 24));
constant audio_att      : std_logic_vector( 4 downto 0) := "00000";
constant audio_mix      : std_logic_vector( 1 downto 0) := "00"; -- 0 - no mix, 1 - 25%, 2 - 50%, 3 - 100% (mono)

end package globals;
