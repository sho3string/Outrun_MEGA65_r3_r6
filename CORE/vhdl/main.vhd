----------------------------------------------------------------------------------
-- MiSTer2MEGA65 Framework
--
-- Wrapper for the Out Run core (jtoutrun by jotego)
--
-- Everything that is MEGA65 specific lives here: controls, DIP switches from
-- the On-Screen-Menu, video/audio formatting and the ROM download bus.
-- The game itself, its BRAM memories and the clock enables are in
-- CORE/verilog/jtoutrun_m2m.v.
--
-- MiSTer2MEGA65 done by sy2002 and MJoergen in 2022
-- Licensed under GPL v3
----------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

library work;
use work.video_modes_pkg.all;
use work.globals.all;

entity main is
   generic (
      G_VDNUM                 : natural
   );
   port (
      clk_main_i              : in  std_logic;
      reset_soft_i            : in  std_logic;
      reset_hard_i            : in  std_logic;
      pause_i                 : in  std_logic;

      clk_main_speed_i        : in  natural;

      osm_control_i           : in  std_logic_vector(255 downto 0);

      -- QNICE ROM download bus (QNICE clock domain). One device per ROM file.
      dn_clk_i                : in  std_logic;
      dn_addr_i               : in  std_logic_vector(19 downto 0);
      dn_dev_i                : in  std_logic_vector(15 downto 0);
      dn_data_i               : in  std_logic_vector(7 downto 0);
      dn_wr_i                 : in  std_logic;
      dn_wait_o               : out std_logic;

      -- HyperRAM (hr_clk domain): PCM samples, sprites, sprite frame buffer
      hr_clk_i                : in  std_logic;
      hr_rst_i                : in  std_logic;
      hr_read_o               : out std_logic;
      hr_write_o              : out std_logic;
      hr_address_o            : out std_logic_vector(31 downto 0);
      hr_burstcount_o         : out std_logic_vector(7 downto 0);
      hr_writedata_o          : out std_logic_vector(15 downto 0);
      hr_byteenable_o         : out std_logic_vector(1 downto 0);
      hr_readdata_i           : in  std_logic_vector(15 downto 0);
      hr_readdatavalid_i      : in  std_logic;
      hr_waitrequest_i        : in  std_logic;

      -- Video output
      video_ce_o              : out std_logic;
      video_ce_ovl_o          : out std_logic;
      video_red_o             : out std_logic_vector(7 downto 0);
      video_green_o           : out std_logic_vector(7 downto 0);
      video_blue_o            : out std_logic_vector(7 downto 0);
      video_vs_o              : out std_logic;
      video_hs_o              : out std_logic;
      video_hblank_o          : out std_logic;
      video_vblank_o          : out std_logic;

      -- Audio output (Signed PCM)
      audio_left_o            : out signed(15 downto 0);
      audio_right_o           : out signed(15 downto 0);

      -- M2M Keyboard interface
      kb_key_num_i            : in  integer range 0 to 79;
      kb_key_pressed_n_i      : in  std_logic;

      -- MEGA65 joysticks and paddles
      joy_1_up_n_i            : in  std_logic;
      joy_1_down_n_i          : in  std_logic;
      joy_1_left_n_i          : in  std_logic;
      joy_1_right_n_i         : in  std_logic;
      joy_1_fire_n_i          : in  std_logic;

      joy_2_up_n_i            : in  std_logic;
      joy_2_down_n_i          : in  std_logic;
      joy_2_left_n_i          : in  std_logic;
      joy_2_right_n_i         : in  std_logic;
      joy_2_fire_n_i          : in  std_logic;

      pot1_x_i                : in  std_logic_vector(7 downto 0);
      pot1_y_i                : in  std_logic_vector(7 downto 0);
      pot2_x_i                : in  std_logic_vector(7 downto 0);
      pot2_y_i                : in  std_logic_vector(7 downto 0)
   );
end entity main;

architecture synthesis of main is

   -- Verilog top level of the game (CORE/verilog/jtoutrun_m2m.v)
   component jtoutrun_m2m is
      port (
         clk                  : in  std_logic;
         rst                  : in  std_logic;
         dn_clk               : in  std_logic;
         dn_we                : in  std_logic;
         dn_idx               : in  std_logic_vector(2 downto 0);
         dn_addr              : in  std_logic_vector(19 downto 0);
         dn_data              : in  std_logic_vector(7 downto 0);
         dn_wait              : out std_logic;
         cab_1p               : in  std_logic_vector(1 downto 0);
         coin                 : in  std_logic_vector(1 downto 0);
         service              : in  std_logic;
         dip_test             : in  std_logic;
         dip_pause            : in  std_logic;
         joystick1            : in  std_logic_vector(7 downto 0);
         joyana_l1            : in  std_logic_vector(15 downto 0);
         dipsw                : in  std_logic_vector(31 downto 0);
         gfx_en               : in  std_logic_vector(3 downto 0);
         pcm_en               : in  std_logic;
         hr_clk               : in  std_logic;
         hr_rst               : in  std_logic;
         hr_read              : out std_logic;
         hr_write             : out std_logic;
         hr_address           : out std_logic_vector(31 downto 0);
         hr_burstcount        : out std_logic_vector(7 downto 0);
         hr_writedata         : out std_logic_vector(15 downto 0);
         hr_byteenable        : out std_logic_vector(1 downto 0);
         hr_readdata          : in  std_logic_vector(15 downto 0);
         hr_readdatavalid     : in  std_logic;
         hr_waitrequest       : in  std_logic;
         pxl_cen              : out std_logic;
         pxl2_cen             : out std_logic;
         red                  : out std_logic_vector(4 downto 0);
         green                : out std_logic_vector(4 downto 0);
         blue                 : out std_logic_vector(4 downto 0);
         LHBL                 : out std_logic;
         LVBL                 : out std_logic;
         HS                   : out std_logic;
         VS                   : out std_logic;
         snd_l                : out std_logic_vector(15 downto 0);
         snd_r                : out std_logic_vector(15 downto 0)
      );
   end component;

   -- Keyboard
   signal keyboard_n          : std_logic_vector(79 downto 0);

   -- Same M2M keyboard indices as the Oscar / Double Dragon ports
   constant m65_1             : integer := 56;  -- Start 1
   constant m65_2             : integer := 59;  -- Start 2
   constant m65_5             : integer := 16;  -- Coin 1
   constant m65_6             : integer := 19;  -- Coin 2
   constant m65_9             : integer := 32;  -- Service
   constant m65_up_crsr       : integer := 73;
   constant m65_vert_crsr     : integer := 7;   -- cursor down
   constant m65_left_crsr     : integer := 74;
   constant m65_horz_crsr     : integer := 2;   -- cursor right
   constant m65_z             : integer := 12;  -- Accelerate
   constant m65_x             : integer := 23;  -- Brake
   constant m65_c             : integer := 20;  -- Gear
   constant m65_capslock      : integer := 72;  -- Pause

   signal reset               : std_logic;

   -- Mouse steering. The wheel ADC range Out Run uses is about +/-96 around
   -- the centre. "Mouse sensitivity" sets how many mouse counts that takes:
   --   Very low 384, Low 192, Medium 96, High 48, Very high 24
   -- (at ~200 counts per inch: 2", 1", 1/2", 1/4", 1/8" from centre to lock).
   -- The gear stick travel scales the same way: 128, 64, 32, 16, 8 counts.
   constant C_MOUSE_LOCK      : natural := 96;       -- wheel value at full lock
   constant C_MOUSE_MAXCNT    : natural := 4 * C_MOUSE_LOCK;
   constant C_MOUSE_GEAR      : natural := 32;       -- gear travel at Medium
   constant C_MOUSE_MAXGEAR   : natural := 4 * C_MOUSE_GEAR;

   -- Controls
   signal steer_paddle        : std_logic;
   signal steer_mouse         : std_logic;
   signal steer_1fire         : std_logic;
   signal mouse_q             : std_logic_vector(1 downto 0) := "11";
   signal mouse_pos           : integer range -C_MOUSE_MAXCNT to C_MOUSE_MAXCNT := 0;
   signal mouse_lim           : integer range 0 to C_MOUSE_MAXCNT;
   signal mouse_glim          : integer range 0 to C_MOUSE_MAXGEAR;
   signal mouse_steer         : integer range -C_MOUSE_LOCK to C_MOUSE_LOCK;
   signal paddle_steer        : integer range -C_MOUSE_LOCK to C_MOUSE_LOCK;
   signal mouse_vq            : std_logic_vector(1 downto 0) := "11";
   signal mouse_vpos          : integer range -C_MOUSE_MAXGEAR to C_MOUSE_MAXGEAR := 0;
   signal mouse_gear_n        : std_logic := '0';   -- '0' = low gear
   signal joy1_dir_n          : std_logic_vector(3 downto 0);
   signal potx_btn_n          : std_logic;
   signal poty_btn_n          : std_logic;
   signal pot_a_n             : std_logic;   -- POT X, or POT Y when swapped
   signal pot_b_n             : std_logic;   -- POT Y, or POT X when swapped
   signal btn_brake_n         : std_logic;
   signal btn_gear_n          : std_logic;
   signal joystick1           : std_logic_vector(7 downto 0);
   signal joyana_l1           : std_logic_vector(15 downto 0);
   signal cab_1p              : std_logic_vector(1 downto 0);
   signal coin                : std_logic_vector(1 downto 0);
   signal dip_pause           : std_logic;

   -- DIP switches
   signal coin_a              : std_logic_vector(3 downto 0);
   signal coin_b              : std_logic_vector(3 downto 0);
   signal dsw_a               : std_logic_vector(7 downto 0);
   signal dsw_b               : std_logic_vector(7 downto 0);
   signal cabinet             : std_logic_vector(1 downto 0);
   signal difficulty          : std_logic_vector(1 downto 0);
   signal time_adj            : std_logic_vector(1 downto 0);
   signal dipsw               : std_logic_vector(31 downto 0);

   -- Download
   signal dn_idx              : std_logic_vector(2 downto 0);
   signal dn_we               : std_logic;

   -- Video
   signal pxl_cen             : std_logic;
   signal pxl2_cen            : std_logic;
   signal ovl_div             : std_logic := '0';
   signal vga_15khz           : std_logic;
   signal red5                : std_logic_vector(4 downto 0);
   signal green5              : std_logic_vector(4 downto 0);
   signal blue5               : std_logic_vector(4 downto 0);
   signal lhbl                : std_logic;
   signal lvbl                : std_logic;
   signal hs                  : std_logic;
   signal vs                  : std_logic;

   -- Audio
   signal snd_l               : std_logic_vector(15 downto 0);
   signal snd_r               : std_logic_vector(15 downto 0);

begin

   reset <= reset_soft_i or reset_hard_i;

   ----------------------------------------------------------------------------------
   -- Keyboard
   ----------------------------------------------------------------------------------

   i_keyboard : entity work.keyboard
      port map (
         clk_main_i           => clk_main_i,
         key_num_i            => kb_key_num_i,
         key_pressed_n_i      => kb_key_pressed_n_i,
         example_n_o          => keyboard_n
      );

   ----------------------------------------------------------------------------------
   -- Controls (all active low, jtframe bit order)
   --   joystick1: 0 right, 1 left, 2 down, 3 up, 4 gas, 5 brake, 6 gear, 7 nitro
   --
   -- Steering "Joystick": port 1 steers digitally (full lock, as on MiSTer),
   --   Fire = gas, POT X button = brake, POT Y button = gear.
   -- Steering "Paddle (port 2)": the paddle's POT X steers, its two buttons
   --   (joystick 2 left/right lines) are gas and brake. Port 1 still works.
   -- Steering "Mouse (port 1)": an Amiga mouse in port 1 steers with its
   --   horizontal movement. Left button = gas (fire line), right button =
   --   brake (POT Y). Gear works like a gear stick: push the mouse forward for
   --   high gear, pull it back for low gear ("Gear: toggle" is ignored in this
   --   mode; C still selects low gear while held). The port's direction lines
   --   carry the quadrature signals, so they are not used as a joystick.
   -- Steering "Single fire": for one-button joysticks, as in the Amiga AGA
   --   Out Run. Port 1 left/right steer, fire = gas, down = brake, up =
   --   change gear. Gear always toggles in this mode (each push of up, C or
   --   the POT Y button switches low/high), whatever "Gear: toggle" says.
   --   The POT X/Y buttons keep working, so a second button on pin 9 is a
   --   gear button.
   -- Keyboard always works: cursors, Z gas, X brake, C gear.
   ----------------------------------------------------------------------------------

   steer_paddle <= osm_control_i(C_MENU_STEER_PADDLE);
   steer_mouse  <= osm_control_i(C_MENU_STEER_MOUSE);
   steer_1fire  <= osm_control_i(C_MENU_STEER_1FIRE);

   -- Amiga mouse, horizontal: H = pin 2 (down line), HQ = pin 4 (right
   -- line). One Gray-code step = one count. The pair is taken as HQ & H so
   -- that moving right counts up (checked on hardware). The lines come
   -- through the M2M joystick debouncer (1 ms), which is fine up to about
   -- 2000 counts/s, far more than steering needs.
   -- The position saturates at full lock, so moving back always re-centres
   -- from where you stopped.

   -- Travel to full lock / gear travel, from "Mouse sensitivity"
   mouse_lim  <= 4 * C_MOUSE_LOCK  when osm_control_i(C_MENU_MSENS_VLOW)  = '1' else
                 2 * C_MOUSE_LOCK  when osm_control_i(C_MENU_MSENS_LOW)   = '1' else
                 C_MOUSE_LOCK / 2  when osm_control_i(C_MENU_MSENS_HIGH)  = '1' else
                 C_MOUSE_LOCK / 4  when osm_control_i(C_MENU_MSENS_VHIGH) = '1' else
                 C_MOUSE_LOCK;
   mouse_glim <= 4 * C_MOUSE_GEAR  when osm_control_i(C_MENU_MSENS_VLOW)  = '1' else
                 2 * C_MOUSE_GEAR  when osm_control_i(C_MENU_MSENS_LOW)   = '1' else
                 C_MOUSE_GEAR / 2  when osm_control_i(C_MENU_MSENS_HIGH)  = '1' else
                 C_MOUSE_GEAR / 4  when osm_control_i(C_MENU_MSENS_VHIGH) = '1' else
                 C_MOUSE_GEAR;

   -- Scale the count to the wheel range (+/-C_MOUSE_LOCK). Clamped, because
   -- right after the sensitivity is raised mouse_pos can be above the new
   -- limit for one clock.
   -- Paddle steering. The paddle reads 0..255 over its turn, centre 128.
   -- Full lock is +/-C_MOUSE_LOCK (96, the range Out Run's wheel ADC uses).
   -- "Paddle sensitivity" sets how much of the turn reaches full lock:
   --   Low x3/4 (the whole turn), Medium x1 (3/4 of the turn, as before),
   --   High x3/2 (1/2 of the turn), Very high x2 (3/8 of the turn).
   p_paddle_steer : process(all)
      variable c : integer range -128 to 127;
      variable v : integer range -256 to 254;
   begin
      c := to_integer(signed(pot2_x_i xor x"80"));
      if    osm_control_i(C_MENU_PSENS_LOW)   = '1' then v := c - c / 4;
      elsif osm_control_i(C_MENU_PSENS_HIGH)  = '1' then v := c + c / 2;
      elsif osm_control_i(C_MENU_PSENS_VHIGH) = '1' then v := c * 2;
      else                                               v := c;
      end if;
      if v > C_MOUSE_LOCK then
         v := C_MOUSE_LOCK;
      elsif v < -C_MOUSE_LOCK then
         v := -C_MOUSE_LOCK;
      end if;
      paddle_steer <= v;
   end process p_paddle_steer;

   p_mouse_steer : process(all)
      variable v : integer range -4 * C_MOUSE_MAXCNT to 4 * C_MOUSE_MAXCNT;
   begin
      if    osm_control_i(C_MENU_MSENS_VLOW)  = '1' then v := mouse_pos / 4;
      elsif osm_control_i(C_MENU_MSENS_LOW)   = '1' then v := mouse_pos / 2;
      elsif osm_control_i(C_MENU_MSENS_HIGH)  = '1' then v := mouse_pos * 2;
      elsif osm_control_i(C_MENU_MSENS_VHIGH) = '1' then v := mouse_pos * 4;
      else                                               v := mouse_pos;
      end if;
      if v > C_MOUSE_LOCK then
         v := C_MOUSE_LOCK;
      elsif v < -C_MOUSE_LOCK then
         v := -C_MOUSE_LOCK;
      end if;
      mouse_steer <= v;
   end process p_mouse_steer;

   p_mouse : process(clk_main_i)
      variable q_new : std_logic_vector(1 downto 0);
   begin
      if rising_edge(clk_main_i) then
         q_new   := joy_1_right_n_i & joy_1_down_n_i;   -- HQ & H: right = positive (tested)
         mouse_q <= q_new;
         if steer_mouse = '0' or reset = '1' then
            mouse_pos <= 0;
         elsif mouse_pos > mouse_lim then                -- sensitivity was raised
            mouse_pos <= mouse_lim;
         elsif mouse_pos < -mouse_lim then
            mouse_pos <= -mouse_lim;
         elsif (q_new(1) xor mouse_q(1)) /= (q_new(0) xor mouse_q(0)) then  -- exactly one line changed
            if (mouse_q(1) xor q_new(0)) = '1' then
               if mouse_pos < mouse_lim then
                  mouse_pos <= mouse_pos + 1;
               end if;
            else
               if mouse_pos > -mouse_lim then
                  mouse_pos <= mouse_pos - 1;
               end if;
            end if;
         end if;
      end if;
   end process p_mouse;

   -- Vertical: V = pin 1 (up line), VQ = pin 3 (left line). The position
   -- saturates at +/-mouse_glim; reaching the forward end selects high gear,
   -- reaching the back end low gear. In between the gear does not change, so
   -- small vertical drift while steering does not shift.
   p_mouse_gear : process(clk_main_i)
      variable q_new : std_logic_vector(1 downto 0);
   begin
      if rising_edge(clk_main_i) then
         q_new    := joy_1_up_n_i & joy_1_left_n_i;
         mouse_vq <= q_new;
         if steer_mouse = '0' or reset = '1' then
            mouse_vpos   <= 0;
            mouse_gear_n <= '0';            -- start in low gear
         else
            if mouse_vpos > mouse_glim then
               mouse_vpos <= mouse_glim;
            elsif mouse_vpos < -mouse_glim then
               mouse_vpos <= -mouse_glim;
            elsif (q_new(1) xor mouse_vq(1)) /= (q_new(0) xor mouse_vq(0)) then
               if (mouse_vq(1) xor q_new(0)) = '1' then
                  if mouse_vpos < mouse_glim then
                     mouse_vpos <= mouse_vpos + 1;
                  end if;
               else
                  if mouse_vpos > -mouse_glim then
                     mouse_vpos <= mouse_vpos - 1;
                  end if;
               end if;
            end if;
            if mouse_vpos >= mouse_glim then
               mouse_gear_n <= '1';         -- forward: high gear
            elsif mouse_vpos <= -mouse_glim then
               mouse_gear_n <= '0';         -- back: low gear
            end if;
         end if;
      end if;
   end process p_mouse_gear;

   -- joystick port 1 directions (disabled while a mouse is plugged in there)
   joy1_dir_n <= "1111" when steer_mouse = '1' else
                 joy_1_up_n_i & joy_1_down_n_i & joy_1_left_n_i & joy_1_right_n_i;

   -- POT lines used as buttons (same scheme as the Oscar port)
   potx_btn_n <= '0' when steer_paddle = '0' and pot1_x_i(7) = osm_control_i(C_MENU_POTPOL_HIGH) else '1';
   poty_btn_n <= '0' when steer_paddle = '0' and pot1_y_i(7) = osm_control_i(C_MENU_POTPOL_HIGH) else '1';

   joystick1(0) <= joy1_dir_n(0)   and keyboard_n(m65_horz_crsr);
   joystick1(1) <= joy1_dir_n(1)   and keyboard_n(m65_left_crsr);
   joystick1(2) <= joy1_dir_n(2)   and keyboard_n(m65_vert_crsr);
   joystick1(3) <= joy1_dir_n(3)   and keyboard_n(m65_up_crsr);
   joystick1(4) <= joy_1_fire_n_i  and keyboard_n(m65_z) and (joy_2_left_n_i  or not steer_paddle);
   -- Which POT button does what. Without "Swap POT X and Y":
   --   joystick: POT X = brake, POT Y = gear
   --   mouse:    right button (POT Y) = brake, POT X (no button on an Amiga
   --             mouse) = gear
   -- With the swap, the two functions change places in both modes.
   pot_a_n     <= poty_btn_n when osm_control_i(C_MENU_POT_SWAP) = '1' else potx_btn_n;
   pot_b_n     <= potx_btn_n when osm_control_i(C_MENU_POT_SWAP) = '1' else poty_btn_n;
   btn_brake_n <= pot_b_n when steer_mouse = '1' else pot_a_n;
   btn_gear_n  <= pot_a_n when steer_mouse = '1' else pot_b_n;

   joystick1(5) <= btn_brake_n     and keyboard_n(m65_x) and (joy_2_right_n_i or not steer_paddle)
                                   and (joy1_dir_n(2)   or not steer_1fire);    -- single fire: down
   joystick1(6) <= btn_gear_n      and keyboard_n(m65_c)
                                   and (mouse_gear_n    or not steer_mouse)     -- mouse: gear stick
                                   and (joy1_dir_n(3)   or not steer_1fire);    -- single fire: up
   joystick1(7) <= '1';                                  -- Nitro (Turbo Out Run only)

   -- Analog wheel: the core reads joyana_l1[7:0] xor 0x80, so centre = 0.
   -- Digital left/right override it with full lock.
   joyana_l1 <= x"00" & std_logic_vector(to_signed(paddle_steer, 8))      when steer_paddle = '1' else
                x"00" & std_logic_vector(to_signed(mouse_steer, 8))        when steer_mouse  = '1' else
                (others => '0');

   cab_1p(0) <= keyboard_n(m65_1);
   cab_1p(1) <= keyboard_n(m65_2);
   coin(0)   <= keyboard_n(m65_5);
   coin(1)   <= keyboard_n(m65_6);

   -- Pause: M2M pause (e.g. while the OSD is open, see OPTM_PAUSE) or Caps Lock
   dip_pause <= (not pause_i) and keyboard_n(m65_capslock);

   ----------------------------------------------------------------------------------
   -- DIP switches (MAME / MRA bit layout, defaults as in the MRA: ff,f9,ff)
   ----------------------------------------------------------------------------------

   coin_a <= x"E" when osm_control_i(C_MENU_COIN_1C2C) = '1' else
             x"D" when osm_control_i(C_MENU_COIN_1C3C) = '1' else
             x"9" when osm_control_i(C_MENU_COIN_2C1C) = '1' else
             x"8" when osm_control_i(C_MENU_COIN_3C1C) = '1' else
             x"0" when osm_control_i(C_MENU_COIN_FREE) = '1' else
             x"F";
   -- Free play needs both coin slots set to 0
   coin_b <= x"0" when osm_control_i(C_MENU_COIN_FREE) = '1' else x"F";

   cabinet    <= "10" when osm_control_i(C_MENU_CAB_COCKPIT) = '1' else
                 "11" when osm_control_i(C_MENU_CAB_MOVING)  = '1' else
                 "01";                                             -- Mini Up

   -- Encoding for both: 0 Hardest, 1 Hard, 2 Easy, 3 Normal
   difficulty <= "10" when osm_control_i(C_MENU_DIFF_EASY)    = '1' else
                 "01" when osm_control_i(C_MENU_DIFF_HARD)    = '1' else
                 "00" when osm_control_i(C_MENU_DIFF_HARDEST) = '1' else
                 "11";
   time_adj   <= "10" when osm_control_i(C_MENU_TIME_EASY)    = '1' else
                 "01" when osm_control_i(C_MENU_TIME_HARD)    = '1' else
                 "00" when osm_control_i(C_MENU_TIME_HARDEST) = '1' else
                 "11";

   dsw_a <= coin_b & coin_a;
   dsw_b <= difficulty & time_adj & '1' & (not osm_control_i(C_MENU_DEMO_SOUNDS)) & cabinet;

   -- bit 16: gear button 0 = toggle, 1 = hold for low
   --         (mouse: always hold, the mouse is a gear stick; single fire:
   --         always toggle, up changes gear)
   -- bit 17: gear indicator 0 = on, 1 = off
   dipsw <= "11111111111111" &
            (not osm_control_i(C_MENU_GEAR_SHOW)) &
            (not ((osm_control_i(C_MENU_GEAR_TOGGLE) and not steer_mouse) or steer_1fire)) &
            dsw_b & dsw_a;

   ----------------------------------------------------------------------------------
   -- ROM download: map the QNICE device to a ROM index for jtoutrun_m2m
   ----------------------------------------------------------------------------------

   dn_idx <= "000" when dn_dev_i = C_DEV_OR_MAIN  else
             "001" when dn_dev_i = C_DEV_OR_SUB   else
             "010" when dn_dev_i = C_DEV_OR_SND   else
             "011" when dn_dev_i = C_DEV_OR_TILES else
             "100" when dn_dev_i = C_DEV_OR_ROAD0 else
             "101" when dn_dev_i = C_DEV_OR_ROAD1 else
             "111";
   dn_we  <= dn_wr_i when dn_idx /= "111" else '0';

   ----------------------------------------------------------------------------------
   -- The game
   ----------------------------------------------------------------------------------

   i_outrun : jtoutrun_m2m
      port map (
         clk                  => clk_main_i,
         rst                  => reset,

         dn_clk               => dn_clk_i,
         dn_we                => dn_we,
         dn_idx               => dn_idx,
         dn_addr              => dn_addr_i,
         dn_data              => dn_data_i,
         dn_wait              => dn_wait_o,

         cab_1p               => cab_1p,
         coin                 => coin,
         service              => keyboard_n(m65_9),
         dip_test             => '1',
         dip_pause            => dip_pause,
         joystick1            => joystick1,
         joyana_l1            => joyana_l1,
         dipsw                => dipsw,
         gfx_en               => "1111",
         pcm_en               => '1',                     -- PCM samples come from HyperRAM

         hr_clk               => hr_clk_i,
         hr_rst               => hr_rst_i,
         hr_read              => hr_read_o,
         hr_write             => hr_write_o,
         hr_address           => hr_address_o,
         hr_burstcount        => hr_burstcount_o,
         hr_writedata         => hr_writedata_o,
         hr_byteenable        => hr_byteenable_o,
         hr_readdata          => hr_readdata_i,
         hr_readdatavalid     => hr_readdatavalid_i,
         hr_waitrequest       => hr_waitrequest_i,

         pxl_cen              => pxl_cen,
         pxl2_cen             => pxl2_cen,
         red                  => red5,
         green                => green5,
         blue                 => blue5,
         LHBL                 => lhbl,
         LVBL                 => lvbl,
         HS                   => hs,
         VS                   => vs,

         snd_l                => snd_l,
         snd_r                => snd_r
      );

   audio_left_o  <= signed(snd_l);
   audio_right_o <= signed(snd_r);

   ----------------------------------------------------------------------------------
   -- Video output to MiSTer2MEGA65: 320x224, 5 bits per colour expanded to 8
   ----------------------------------------------------------------------------------

   video_ce_o      <= pxl_cen;
   -- OSM pixel enable for the analog (VGA) output. The OSM counts its x
   -- position in pulses of this enable while DE is high (vga_recover_counters),
   -- so it must tick 640 times (VGA_DX) per visible line of the VGA signal:
   --   * Standard VGA (scandoubler on): a line lasts half as long, so it needs
   --     4 x pxl_cen = clk/2. With pxl2_cen the OSM saw only 320 pixels and
   --     drew everything twice as wide (seen on a VGA monitor, Dec 2026).
   --   * 15 kHz modes (no scandoubler): 2 x pxl_cen = pxl2_cen.
   -- HDMI has its own OSM clocking and is not affected.
   vga_15khz <= osm_control_i(C_MENU_VGA_15KHZHSVS) or osm_control_i(C_MENU_VGA_15KHZCS);

   p_ovl_div : process(clk_main_i)
   begin
      if rising_edge(clk_main_i) then
         ovl_div <= not ovl_div;
      end if;
   end process p_ovl_div;

   video_ce_ovl_o  <= pxl2_cen when vga_15khz = '1' else ovl_div;

   video_red_o     <= red5   & red5(4 downto 2);
   video_green_o   <= green5 & green5(4 downto 2);
   video_blue_o    <= blue5  & blue5(4 downto 2);

   video_hs_o      <= hs;
   video_vs_o      <= vs;

   video_hblank_o  <= not lhbl;
   video_vblank_o  <= not lvbl;

end architecture synthesis;