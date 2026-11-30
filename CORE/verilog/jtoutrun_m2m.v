/*  jtoutrun_m2m.v

    MiSTer2MEGA65 top level for Jotego's Out Run core (jtoutrun_game).

    This replaces the jtframe-generated jtoutrun_game_sdram.v: every SDRAM bus
    from cfg/mem.yaml is served from FPGA block RAM, except the Sega PCM
    samples (stage 2) and the sprites (stage 3), which come from HyperRAM
    through small caches.

    Clock: one clock (clk, ~50.318 MHz) for game, clk48 and sound, as on MiSTer
    with JTFRAME_PLL6293. Clock enables are copied from the generated wrapper.

    ROM download: QNICE writes one byte per access in its own clock domain.
    or_dl_cdc moves each byte into the core clock domain and stalls QNICE
    (dn_wait) while a byte is in flight, so no write can be lost.

    Byte order of all multi-byte ROM files: little endian, i.e. the byte at
    an even address goes to D[7:0] (same as jtframe_dwnld with SWAB=1).

    Memory map in BRAM (bytes):
      main ROM 256k, sub ROM 256k, Z80 ROM 32k (file is 32k mirrored to 64k),
      tiles 256k + a 16k copy for the char layer, road 2 x 32k,
      VRAM 64k, sub RAM 32k, work RAM 32k.

    Licensed under GPL v3, like jtoutrun and MiSTer2MEGA65.
*/

module jtoutrun_m2m(
    input             clk,
    input             rst,

    // QNICE download bus (QNICE clock domain, sampled on the falling edge)
    input             dn_clk,
    input             dn_we,        // ce & we of one of the ROM devices
    input      [ 2:0] dn_idx,       // 0 main, 1 sub, 2 snd, 3 tiles, 4 road0, 5 road1
    input      [19:0] dn_addr,
    input      [ 7:0] dn_data,
    output            dn_wait,

    // Cabinet, all active low (jtframe convention)
    input      [ 1:0] cab_1p,
    input      [ 1:0] coin,
    input             service,
    input             dip_test,
    input             dip_pause,
    // joystick1: 0 right, 1 left, 2 down, 3 up, 4 gas, 5 brake, 6 gear, 7 nitro
    input      [ 7:0] joystick1,
    input      [15:0] joyana_l1,    // [7:0] signed steering, 0 = centre
    input      [31:0] dipsw,
    input      [ 3:0] gfx_en,
    input             pcm_en,       // 0 mutes the Sega PCM channels

    // HyperRAM (hr_clk domain, Avalon MM, 16-bit words): PCM samples, sprites
    // and the line-frame buffer for the sprite layer.
    // The M2M loader stores one ROM byte per 16-bit word (in bits 7:0).
    input             hr_clk,
    input             hr_rst,
    output            hr_read,
    output            hr_write,
    output     [31:0] hr_address,
    output     [ 7:0] hr_burstcount,
    output     [15:0] hr_writedata,
    output     [ 1:0] hr_byteenable,
    input      [15:0] hr_readdata,
    input             hr_readdatavalid,
    input             hr_waitrequest,

    // Video
    output            pxl_cen,
    output            pxl2_cen,
    output     [ 4:0] red,
    output     [ 4:0] green,
    output     [ 4:0] blue,
    output            LHBL,
    output            LVBL,
    output            HS,
    output            VS,

    // Audio
    output reg signed [15:0] snd_l,
    output reg signed [15:0] snd_r
);

// ---------------------------------------------------------------------------
// ROM download into the core clock domain
// ---------------------------------------------------------------------------
wire        prog_we;
wire [ 2:0] prog_idx;
wire [19:0] prog_addr;
wire [ 7:0] prog_data;

or_dl_cdc u_cdc(
    .dn_clk     ( dn_clk    ),
    .dn_we      ( dn_we     ),
    .dn_idx     ( dn_idx    ),
    .dn_addr    ( dn_addr   ),
    .dn_data    ( dn_data   ),
    .dn_wait    ( dn_wait   ),
    .clk        ( clk       ),
    .prog_we    ( prog_we   ),
    .prog_idx   ( prog_idx  ),
    .prog_addr  ( prog_addr ),
    .prog_data  ( prog_data )
);

wire we_main  = prog_we && prog_idx==3'd0;
wire we_sub   = prog_we && prog_idx==3'd1;
wire we_snd   = prog_we && prog_idx==3'd2;
wire we_tiles = prog_we && prog_idx==3'd3;
wire we_road0 = prog_we && prog_idx==3'd4;
wire we_road1 = prog_we && prog_idx==3'd5;

// ---------------------------------------------------------------------------
// Clock enables (identical to the generated jtoutrun_game_sdram.v)
// ---------------------------------------------------------------------------
reg  [2:0] pxl_cnt = 0;
reg        pxl_cen_r = 0, pxl2_cen_r = 0;
wire       cen_pcm, cen_fm, cen_fm2;
wire       pcm_cs, pcm_ok;

always @(posedge clk) begin
    pxl_cnt    <= pxl_cnt + 3'd1;
    pxl2_cen_r <= pxl_cnt[1:0] == 2'd3;
    pxl_cen_r  <= pxl_cnt      == 3'd7;
end
assign pxl_cen  = pxl_cen_r;
assign pxl2_cen = pxl2_cen_r;

// 7999999 = 50318176*7851/49381 Hz
jtframe_gated_cen #(.W(1),.NUM(7851),.DEN(49381),.MFREQ(50318)) u_cen_pcm(
    .rst    ( rst               ),
    .clk    ( clk               ),
    .busy   ( pcm_cs & ~pcm_ok  ),
    .cen    ( cen_pcm           ),
    .fave   (                   ),
    .fworst (                   )
);

// 4000000 = 50318176*5123/64445 Hz
jtframe_gated_cen #(.W(2),.NUM(5123),.DEN(64445),.MFREQ(50318)) u_cen_fm(
    .rst    ( rst               ),
    .clk    ( clk               ),
    .busy   ( 1'b0              ),
    .cen    ( { cen_fm2, cen_fm } ),
    .fave   (                   ),
    .fworst (                   )
);

// ---------------------------------------------------------------------------
// Game
// ---------------------------------------------------------------------------
wire        mute;
wire signed [15:0] fm_l, fm_r, pcm_l, pcm_r;

wire [14:1] rd0_addr, rd1_addr;
wire [15:0] rd0_data, rd1_data;
wire [15:0] wram_dout;
wire [ 1:0] wram_we;
wire [14:1] nvram_addr;
wire [15:0] nvram_din;
wire [ 1:0] nvram_we;
wire        gfx_cs;

wire [15:0] xram_data, xram_din;
wire        xram_cs, xram_we, xram_ok;
wire [15:1] xram_addr;
wire [ 1:0] xram_dsn;

wire [15:0] subram_data, subram_din;
wire        subram_cs, subram_we, subram_ok;
wire [14:1] subram_addr;
wire [ 1:0] subram_dsn;

wire [15:0] main_data;
wire        main_cs, main_ok;
wire [18:1] main_addr;

wire [15:0] map1_data, map2_data;
wire [15:1] map1_addr, map2_addr;
wire        map1_ok, map2_ok;

wire [15:0] subrom_data;
wire        subrom_cs, subrom_ok;
wire [18:1] subrom_addr;

wire [ 7:0] snd_data;
wire        snd_cs, snd_ok;
wire [15:0] snd_addr;

wire [ 7:0] pcm_data;
wire [18:0] pcm_addr;

wire [31:0] char_data, scr1_data, scr2_data, obj_data;
wire [13:2] char_addr;
wire [17:2] scr1_addr, scr2_addr;
wire [19:2] obj_addr;
wire        char_ok, scr1_ok, scr2_ok, obj_ok, obj_cs;

wire [ 7:0] ioctl_din, st_dout, debug_view;
wire        dip_flip;

// line-frame buffer signals
wire [ 7:0] game_vrender, ln_v;
wire [ 8:0] game_hdump, ln_addr;
wire [15:0] ln_data, ln_dout, ln_pxl;
wire        ln_done, ln_we, fb_keep, ln_hs, ln_vs, ln_lvbl;

jtoutrun_game u_game(
    .rst        ( rst       ),
    .clk        ( clk       ),
    .rst24      ( rst       ),
    .clk24      ( clk       ),
    .rst48      ( rst       ),
    .clk48      ( clk       ),
    .rst96      ( rst       ),
    .clk96      ( clk       ),

    .pxl2_cen   ( pxl2_cen  ),
    .pxl_cen    ( pxl_cen   ),
    .red        ( red       ),
    .green      ( green     ),
    .blue       ( blue      ),
    .LHBL       ( LHBL      ),
    .LVBL       ( LVBL      ),
    .HS         ( HS        ),
    .VS         ( VS        ),

    .cab_1p     ( { 2'b11, cab_1p } ),
    .coin       ( { 2'b11, coin   } ),
    .joystick1  ( joystick1 ),
    .joystick2  ( 8'hff     ),
    .joystick3  ( 8'hff     ),
    .joystick4  ( 8'hff     ),
    .dial_x     ( 2'd0      ),
    .dial_y     ( 2'd0      ),
    .joyana_l1  ( joyana_l1 ),
    .joyana_l2  ( 16'd0     ),
    .joyana_l3  ( 16'd0     ),
    .joyana_l4  ( 16'd0     ),
    .joyana_r1  ( 16'd0     ),  // ctrl_type 0: gas/brake come from the digital buttons
    .joyana_r2  ( 16'd0     ),
    .joyana_r3  ( 16'd0     ),
    .joyana_r4  ( 16'd0     ),

    .snd_en     ( 6'h3f     ),
    .snd_vol    ( 8'hff     ),
    .status     ( 32'd0     ),  // status[22:20] = ctrl_type = 0
    .dipsw      ( dipsw     ),
    .dip_pause  ( dip_pause ),
    .dip_test   ( dip_test  ),
    .service    ( service   ),
    .tilt       ( 1'b1      ),
    .dip_flip   ( dip_flip  ),
    .dip_fxlevel( 2'd0      ),

    .st_addr    ( 8'd0      ),
    .st_dout    ( st_dout   ),
    .gfx_en     ( gfx_en    ),
    .debug_bus  ( 8'd0      ),
    .debug_view ( debug_view),

    .cen_pcm    ( cen_pcm   ),
    .cen_fm     ( cen_fm    ),
    .cen_fm2    ( cen_fm2   ),

    .mute       ( mute      ),
    .fm_l       ( fm_l      ),
    .fm_r       ( fm_r      ),
    .pcm_l      ( pcm_l     ),
    .pcm_r      ( pcm_r     ),

    // The ROMs are not downloaded through the game: no header, no key PROM
    .prog_addr  ( 22'd0     ),
    .prog_data  ( 8'd0      ),
    .prog_we    ( 1'b0      ),
    .prog_ba    ( 2'd0      ),
    .ioctl_addr ( 26'd0     ),
    .prom_we    ( 1'b0      ),
    .header     ( 1'b0      ),
    .ioctl_wr   ( 1'b0      ),
    .ioctl_din  ( ioctl_din ),
    .ioctl_dout ( 8'd0      ),
    .ioctl_ram  ( 1'b0      ),
    .ioctl_cart ( 1'b0      ),

    .rd0_addr   ( rd0_addr  ),
    .rd0_data   ( rd0_data  ),
    .rd1_addr   ( rd1_addr  ),
    .rd1_data   ( rd1_data  ),
    .nvram_addr ( nvram_addr),
    .nvram_din  ( nvram_din ),
    .nvram_dout ( 16'd0     ),
    .nvram_we   ( nvram_we  ),
    .wram_dout  ( wram_dout ),
    .wram_we    ( wram_we   ),
    .gfx_cs     ( gfx_cs    ),

    .xram_data  ( xram_data ),
    .xram_cs    ( xram_cs   ),
    .xram_addr  ( xram_addr ),
    .xram_we    ( xram_we   ),
    .xram_din   ( xram_din  ),
    .xram_dsn   ( xram_dsn  ),
    .xram_ok    ( xram_ok   ),

    .subram_data( subram_data ),
    .subram_cs  ( subram_cs   ),
    .subram_addr( subram_addr ),
    .subram_we  ( subram_we   ),
    .subram_din ( subram_din  ),
    .subram_dsn ( subram_dsn  ),
    .subram_ok  ( subram_ok   ),

    .main_data  ( main_data ),
    .main_cs    ( main_cs   ),
    .main_addr  ( main_addr ),
    .main_ok    ( main_ok   ),

    .map1_data  ( map1_data ),
    .map1_addr  ( map1_addr ),
    .map1_ok    ( map1_ok   ),
    .map2_data  ( map2_data ),
    .map2_addr  ( map2_addr ),
    .map2_ok    ( map2_ok   ),

    .subrom_data( subrom_data ),
    .subrom_cs  ( subrom_cs   ),
    .subrom_addr( subrom_addr ),
    .subrom_ok  ( subrom_ok   ),

    .snd_data   ( snd_data  ),
    .snd_cs     ( snd_cs    ),
    .snd_addr   ( snd_addr  ),
    .snd_ok     ( snd_ok    ),

    .pcm_data   ( pcm_data  ),
    .pcm_cs     ( pcm_cs    ),
    .pcm_addr   ( pcm_addr  ),
    .pcm_ok     ( pcm_ok    ),

    .char_data  ( char_data ),
    .char_addr  ( char_addr ),
    .char_ok    ( char_ok   ),
    .scr1_data  ( scr1_data ),
    .scr1_addr  ( scr1_addr ),
    .scr1_ok    ( scr1_ok   ),
    .scr2_data  ( scr2_data ),
    .scr2_addr  ( scr2_addr ),
    .scr2_ok    ( scr2_ok   ),

    .obj_data   ( obj_data  ),
    .obj_cs     ( obj_cs    ),
    .obj_addr   ( obj_addr  ),
    .obj_ok     ( obj_ok    ),

    // line-frame buffer (sprites)
    .game_vrender( game_vrender ),
    .game_hdump ( game_hdump  ),
    .ln_addr    ( ln_addr     ),
    .ln_data    ( ln_data     ),
    .ln_done    ( ln_done     ),
    .ln_we      ( ln_we       ),
    .fb_keep    ( fb_keep     ),
    .ln_hs      ( ln_hs       ),
    .ln_vs      ( ln_vs       ),
    .ln_lvbl    ( ln_lvbl     ),
    .ln_dout    ( ln_dout     ),
    .ln_pxl     ( ln_pxl      ),
    .ln_v       ( ln_v        )
);

// ---------------------------------------------------------------------------
// HyperRAM clients: Sega PCM samples (stage 2) and sprites (stage 3).
// Both files are auto-loaded by M2M with one ROM byte per 16-bit word (7:0).
//   PCM     C_HMAP_PCM = x"0200" -> word 0x200000, 384k words
//   sprites C_HMAP_OBJ = x"0260" -> word 0x260000,   1M words
//   frame   two sprite frames, 2 x 256 lines x 512 pixels x 16 bit
//           -> word 0x360000, 256k words (written and read by the core only)
// Each cache asks the HyperRAM domain for one burst at a time through a
// req/ack toggle; or_hr_sched serves all clients on one Avalon port.
// ---------------------------------------------------------------------------
localparam [31:0] HR_PCM_BASE = 32'h0020_0000,
                  HR_OBJ_BASE = 32'h0026_0000,
                  HR_LFB_BASE = 32'h0036_0000;

wire        pcm_req, pcm_ack, obj_req, obj_ack;
wire [31:0] pcm_hr_addr, obj_hr_addr;
wire [ 63:0] pcm_buf;
wire [255:0] obj_buf;

or_pcm_cache #(.BASE(HR_PCM_BASE)) u_pcm(
    .clk        ( clk           ),
    .rst        ( rst           ),
    .pcm_cs     ( pcm_cs        ),
    .pcm_addr   ( pcm_addr      ),
    .pcm_data   ( pcm_data      ),
    .pcm_ok     ( pcm_ok        ),
    .req        ( pcm_req       ),
    .hr_addr    ( pcm_hr_addr   ),
    .ack        ( pcm_ack       ),
    .buf_data   ( pcm_buf       )
);

or_obj_cache #(.BASE(HR_OBJ_BASE)) u_obj(
    .clk        ( clk           ),
    .rst        ( rst           ),
    .obj_cs     ( obj_cs        ),
    .obj_addr   ( obj_addr      ),
    .obj_data   ( obj_data      ),
    .obj_ok     ( obj_ok        ),
    .req        ( obj_req       ),
    .hr_addr    ( obj_hr_addr   ),
    .ack        ( obj_ack       ),
    .buf_data   ( obj_buf       )
);

// ---------------------------------------------------------------------------
// Line-frame buffer for the sprite layer (JTFRAME_LF_BUFFER), as on MiSTer.
// The game draws each sprite line at its own pace; Jotego's controller
// stores finished lines in a double-buffered frame in HyperRAM and reads the
// line to display back during H blank.
// ---------------------------------------------------------------------------
wire        lf_rd, lf_we, lf_busy, lf_dout_ready;
wire [28:0] lf_addr;
wire [63:0] lf_din;
wire [ 7:0] lf_be, lf_burstcnt, lf_st;
wire [15:0] lf_dout;

or_lfbuf_ddr #(.HW(9),.VW(8)) u_lf_buf(
    .rst        ( rst           ),
    .clk        ( clk           ),
    .pxl_cen    ( pxl_cen       ),
    .vrender    ( game_vrender  ),
    .hdump      ( game_hdump    ),
    .hs         ( HS            ),
    .vs         ( VS            ),
    .lhbl       ( LHBL          ),
    .lvbl       ( LVBL          ),
    .h_step     ( 9'h100        ),
    .v_step     ( 9'h100        ),
    .ln_addr    ( ln_addr       ),
    .ln_data    ( ln_data       ),
    .ln_done    ( ln_done       ),
    .ln_we      ( ln_we         ),
    .fb_keep    ( fb_keep       ),
    .ln_hs      ( ln_hs         ),
    .ln_vs      ( ln_vs         ),
    .ln_lvbl    ( ln_lvbl       ),
    .ln_dout    ( ln_dout       ),
    .ln_pxl     ( ln_pxl        ),
    .ln_v       ( ln_v          ),
    .ddram_clk  (               ),
    .ddram_busy ( lf_busy       ),
    .ddram_burstcnt( lf_burstcnt ),
    .ddram_addr ( lf_addr       ),
    .ddram_dout ( { 48'd0, lf_dout } ),
    .ddram_dout_ready( lf_dout_ready ),
    .ddram_rd   ( lf_rd         ),
    .ddram_din  ( lf_din        ),
    .ddram_be   ( lf_be         ),
    .ddram_we   ( lf_we         ),
    .st_addr    ( 8'd0          ),
    .st_dout    ( lf_st         )
);

wire        lf_cmd_valid, lf_cmd_we, lf_cmd_pop, lf_wr_pop, lf_rd_push;
wire [31:0] lf_cmd_addr;
wire [ 8:0] lf_wr_level;
wire [17:0] lf_wr_data;
wire [15:0] lf_rd_data;

or_lfb_bridge #(.BASE(HR_LFB_BASE)) u_lfb(
    .clk             ( clk           ),
    .rst             ( rst           ),
    .ddram_rd        ( lf_rd         ),
    .ddram_we        ( lf_we         ),
    .ddram_addr      ( lf_addr[17:0] ),
    .ddram_din       ( lf_din[15:0]  ),
    .ddram_be        ( lf_be[1:0]    ),
    .ddram_busy      ( lf_busy       ),
    .ddram_dout      ( lf_dout       ),
    .ddram_dout_ready( lf_dout_ready ),
    .hr_clk          ( hr_clk        ),
    .hr_rst          ( hr_rst        ),
    .lf_cmd_valid    ( lf_cmd_valid  ),
    .lf_cmd_we       ( lf_cmd_we     ),
    .lf_cmd_addr     ( lf_cmd_addr   ),
    .lf_cmd_pop      ( lf_cmd_pop    ),
    .lf_wr_level     ( lf_wr_level   ),
    .lf_wr_data      ( lf_wr_data    ),
    .lf_wr_pop       ( lf_wr_pop     ),
    .lf_rd_data      ( lf_rd_data    ),
    .lf_rd_push      ( lf_rd_push    )
);

or_hr_sched u_hr(
    .hr_clk          ( hr_clk           ),
    .hr_rst          ( hr_rst           ),
    // client 0: PCM, 8 words
    .req0            ( pcm_req          ),
    .addr0           ( pcm_hr_addr      ),
    .ack0            ( pcm_ack          ),
    .buf0            ( pcm_buf          ),
    // client 1: sprites, 32 words
    .req1            ( obj_req          ),
    .addr1           ( obj_hr_addr      ),
    .ack1            ( obj_ack          ),
    .buf1            ( obj_buf          ),
    // client 2: line-frame buffer
    .lf_cmd_valid    ( lf_cmd_valid     ),
    .lf_cmd_we       ( lf_cmd_we        ),
    .lf_cmd_addr     ( lf_cmd_addr      ),
    .lf_cmd_pop      ( lf_cmd_pop       ),
    .lf_wr_level     ( lf_wr_level      ),
    .lf_wr_data      ( lf_wr_data       ),
    .lf_wr_pop       ( lf_wr_pop        ),
    .lf_rd_data      ( lf_rd_data       ),
    .lf_rd_push      ( lf_rd_push       ),
    // Avalon master
    .hr_read         ( hr_read          ),
    .hr_write        ( hr_write         ),
    .hr_address      ( hr_address       ),
    .hr_burstcount   ( hr_burstcount    ),
    .hr_writedata    ( hr_writedata     ),
    .hr_byteenable   ( hr_byteenable    ),
    .hr_readdata     ( hr_readdata      ),
    .hr_readdatavalid( hr_readdatavalid ),
    .hr_waitrequest  ( hr_waitrequest   )
);

// ---------------------------------------------------------------------------
// CPU program ROMs (16 bit, 128k words each). Out Run Rev B uses 256 kB per
// CPU; the upper 128 kB of the 384 kB region only holds 0xFF in the MRA.
// ---------------------------------------------------------------------------
or_rom #(.AW(17),.LANES(2)) u_main(
    .clk     ( clk              ),
    .wr_addr ( prog_addr[17:0]  ),
    .wr_data ( prog_data        ),
    .wr_en   ( we_main          ),
    .rd_addr ( main_addr[17:1]  ),
    .rd_data ( main_data        )
);
or_okgen #(.AW(17)) u_main_ok( .clk(clk), .cs(main_cs), .we(1'b0), .addr(main_addr[17:1]), .ok(main_ok) );

or_rom #(.AW(17),.LANES(2)) u_subrom(
    .clk     ( clk              ),
    .wr_addr ( prog_addr[17:0]  ),
    .wr_data ( prog_data        ),
    .wr_en   ( we_sub           ),
    .rd_addr ( subrom_addr[17:1]),
    .rd_data ( subrom_data      )
);
or_okgen #(.AW(17)) u_subrom_ok( .clk(clk), .cs(subrom_cs), .we(1'b0), .addr(subrom_addr[17:1]), .ok(subrom_ok) );

// Z80 ROM: 32 kB, the file mirrors it to 64 kB
or_rom #(.AW(15),.LANES(1)) u_snd(
    .clk     ( clk              ),
    .wr_addr ( prog_addr[14:0]  ),
    .wr_data ( prog_data        ),
    .wr_en   ( we_snd           ),
    .rd_addr ( snd_addr[14:0]   ),
    .rd_data ( snd_data         )
);
or_okgen #(.AW(15)) u_snd_ok( .clk(clk), .cs(snd_cs), .we(1'b0), .addr(snd_addr[14:0]), .ok(snd_ok) );

// ---------------------------------------------------------------------------
// Tile ROM: 32 bit, 64k words. scr1 on port A, scr2 on port B.
// The char layer reads the first 16 kB, so it gets its own small copy.
// ---------------------------------------------------------------------------
wire tiles_b_busy;
or_rom2 #(.AW(16),.LANES(4)) u_tiles(
    .clk     ( clk              ),
    .wr_addr ( prog_addr[17:0]  ),
    .wr_data ( prog_data        ),
    .wr_en   ( we_tiles         ),
    .a_addr  ( scr1_addr        ),
    .a_data  ( scr1_data        ),
    .b_addr  ( scr2_addr        ),
    .b_data  ( scr2_data        ),
    .b_busy  ( tiles_b_busy     )
);
or_okgen #(.AW(16)) u_scr1_ok( .clk(clk), .cs(1'b1), .we(1'b0), .addr(scr1_addr), .ok(scr1_ok) );
wire scr2_ok_raw;
or_okgen #(.AW(16)) u_scr2_ok( .clk(clk), .cs(1'b1), .we(1'b0), .addr(scr2_addr), .ok(scr2_ok_raw) );
assign scr2_ok = scr2_ok_raw & ~tiles_b_busy;

or_rom #(.AW(12),.LANES(4)) u_char(
    .clk     ( clk              ),
    .wr_addr ( prog_addr[13:0]  ),
    .wr_data ( prog_data        ),
    .wr_en   ( we_tiles && prog_addr[19:14]==0 ),
    .rd_addr ( char_addr        ),
    .rd_data ( char_data        )
);
or_okgen #(.AW(12)) u_char_ok( .clk(clk), .cs(1'b1), .we(1'b0), .addr(char_addr), .ok(char_ok) );

// ---------------------------------------------------------------------------
// Road ROMs (16 bit, 16k words). The core assumes BRAM timing: rd*_ok = 1
// ---------------------------------------------------------------------------
or_rom #(.AW(14),.LANES(2)) u_road0(
    .clk     ( clk              ),
    .wr_addr ( prog_addr[14:0]  ),
    .wr_data ( prog_data        ),
    .wr_en   ( we_road0         ),
    .rd_addr ( rd0_addr         ),
    .rd_data ( rd0_data         )
);

or_rom #(.AW(14),.LANES(2)) u_road1(
    .clk     ( clk              ),
    .wr_addr ( prog_addr[14:0]  ),
    .wr_data ( prog_data        ),
    .wr_en   ( we_road1         ),
    .rd_addr ( rd1_addr         ),
    .rd_data ( rd1_data         )
);

// ---------------------------------------------------------------------------
// Main CPU work RAM (32 kB), same instance as the generated wrapper
// ---------------------------------------------------------------------------
jtframe_dual_ram16 #(.AW(14)) u_wram(
    .clk0   ( clk           ),
    .data0  ( 16'd0         ),
    .addr0  ( 14'd0         ),
    .we0    ( 2'd0          ),
    .q0     (               ),
    .clk1   ( clk           ),
    .data1  ( xram_din      ),
    .addr1  ( main_addr[14:1] ),
    .we1    ( wram_we       ),
    .q1     ( wram_dout     )
);

// ---------------------------------------------------------------------------
// VRAM (64 kB): main CPU on port 0, tile map readers map1/map2 share port 1
// ---------------------------------------------------------------------------
wire [ 1:0] xram_wbe = {2{xram_cs & xram_we}} & ~xram_dsn;
wire [15:1] vmap_addr;
wire [15:0] vmap_q;

jtframe_dual_ram16 #(.AW(15)) u_vram(
    .clk0   ( clk           ),
    .data0  ( xram_din      ),
    .addr0  ( xram_addr     ),
    .we0    ( xram_wbe      ),
    .q0     ( xram_data     ),
    .clk1   ( clk           ),
    .data1  ( 16'd0         ),
    .addr1  ( vmap_addr     ),
    .we1    ( 2'd0          ),
    .q1     ( vmap_q        )
);
or_okgen #(.AW(15)) u_xram_ok( .clk(clk), .cs(xram_cs), .we(xram_we), .addr(xram_addr), .ok(xram_ok) );

or_arb2 #(.AW(15)) u_vmap(
    .clk     ( clk          ),
    .inval   ( |xram_wbe    ),
    .a_addr  ( map1_addr    ),
    .a_data  ( map1_data    ),
    .a_ok    ( map1_ok      ),
    .b_addr  ( map2_addr    ),
    .b_data  ( map2_data    ),
    .b_ok    ( map2_ok      ),
    .ram_addr( vmap_addr    ),
    .ram_q   ( vmap_q       )
);

// ---------------------------------------------------------------------------
// Sub CPU RAM (32 kB)
// ---------------------------------------------------------------------------
wire [1:0] subram_wbe = {2{subram_cs & subram_we}} & ~subram_dsn;

jtframe_dual_ram16 #(.AW(14)) u_subram(
    .clk0   ( clk           ),
    .data0  ( subram_din    ),
    .addr0  ( subram_addr   ),
    .we0    ( subram_wbe    ),
    .q0     ( subram_data   ),
    .clk1   ( clk           ),
    .data1  ( 16'd0         ),
    .addr1  ( 14'd0         ),
    .we1    ( 2'd0          ),
    .q1     (               )
);
or_okgen #(.AW(14)) u_subram_ok( .clk(clk), .cs(subram_cs), .we(subram_we), .addr(subram_addr), .ok(subram_ok) );

// ---------------------------------------------------------------------------
// Audio: FM + PCM, saturated. MiSTer weights them about equally
// (FM 100k, PCM 47k with a 0.43 pre-gain). PCM is muted until stage 2.
// ---------------------------------------------------------------------------
function signed [15:0] sat17( input signed [16:0] v );
    sat17 = (v[16] != v[15]) ? { v[16], {15{~v[16]}} } : v[15:0];
endfunction

wire signed [15:0] pcm_l_g = pcm_en ? pcm_l : 16'sd0;
wire signed [15:0] pcm_r_g = pcm_en ? pcm_r : 16'sd0;

always @(posedge clk) begin
    if( rst || mute ) begin
        snd_l <= 0;
        snd_r <= 0;
    end else begin
        snd_l <= sat17( { fm_l[15], fm_l } + { pcm_l_g[15], pcm_l_g } );
        snd_r <= sat17( { fm_r[15], fm_r } + { pcm_r_g[15], pcm_r_g } );
    end
end

endmodule

// ===========================================================================
// Helpers
// ===========================================================================

// Sega PCM sample cache: 64 lines x 8 bytes, direct mapped on pcm_addr[8:3].
// A miss requests one 8-word burst. pcm_ok stays low until the byte is in
// the cache; the PCM clock enable (jtframe_gated_cen) pauses meanwhile and
// catches up afterwards.
module or_pcm_cache #(parameter [31:0] BASE = 32'h0020_0000) (
    input             clk,
    input             rst,
    input             pcm_cs,
    input      [18:0] pcm_addr,
    output     [ 7:0] pcm_data,
    output            pcm_ok,
    // to/from or_hr_sched
    output reg        req = 0,
    output reg [31:0] hr_addr = 0,      // stable while a request is pending
    input             ack,              // HyperRAM clock domain
    input      [63:0] buf_data          // HyperRAM clock domain, stable once ack toggled
);
(* ram_style = "distributed" *) reg [7:0] mem[0:511];
reg  [ 9:0] tags[0:63];
reg  [63:0] valid = 0;
wire [ 5:0] idx = pcm_addr[8:3];
wire        hit = valid[idx] && tags[idx] == pcm_addr[18:9];

assign pcm_data = mem[pcm_addr[8:0]];
assign pcm_ok   = pcm_cs & hit;

reg         busy = 0, filling = 0;
reg  [15:0] line = 0;
reg  [ 2:0] fcnt = 0;
(* ASYNC_REG = "TRUE" *) reg [1:0] ack_s = 0;

// A request in flight is always completed (also across a core reset), so the
// req/ack toggles can never pair a new request with an old burst.
always @(posedge clk) begin
    ack_s <= { ack_s[0], ack };
    if( !busy ) begin
        if( pcm_cs && !hit ) begin
            line    <= pcm_addr[18:3];
            hr_addr <= BASE + { 13'd0, pcm_addr[18:3], 3'd0 };
            req     <= ~req;
            busy    <= 1;
            valid[idx] <= 0;
        end
    end else if( !filling ) begin
        if( ack_s[1] == req ) begin
            filling <= 1;
            fcnt    <= 0;
        end
    end else begin
        mem[ { line[5:0], fcnt } ] <= buf_data[ 8*fcnt +: 8 ];
        fcnt <= fcnt + 3'd1;
        if( fcnt == 3'd7 ) begin
            tags[ line[5:0] ]  <= line[15:6];
            valid[ line[5:0] ] <= 1;
            filling <= 0;
            busy    <= 0;
        end
    end
    if( rst ) valid <= 0;
end
endmodule

// Sprite ROM cache: 16 lines x 8 dwords (32 bytes = 64 source pixels),
// direct mapped on obj_addr[8:5]. A miss requests one 32-word burst. Every
// time the draw engine moves to a new line, the neighbouring line in the
// same direction is fetched ahead (sprites are read forwards, or backwards
// when they are flipped), so a sprite row streams without waiting.
module or_obj_cache #(parameter [31:0] BASE = 32'h0026_0000) (
    input              clk,
    input              rst,
    input              obj_cs,
    input      [19:2]  obj_addr,
    output     [31:0]  obj_data,
    output             obj_ok,
    // to/from or_hr_sched
    output reg         req = 0,
    output reg [31:0]  hr_addr = 0,
    input              ack,
    input      [255:0] buf_data
);
(* ram_style = "distributed" *) reg [31:0] mem[0:127];
reg  [10:0] tags[0:15];
reg  [15:0] valid = 0;

wire [14:0] la  = obj_addr[19:5];       // line address
wire [ 3:0] idx = la[3:0];
wire        hit = valid[idx] && tags[idx] == la[14:4];

assign obj_data = mem[ obj_addr[8:2] ];
assign obj_ok   = obj_cs & hit;

// read-ahead candidate
reg  [14:0] last_la = 0, pf_la = 0;
reg         pf_pend = 0, dir_dn = 0;
wire [ 3:0] pf_idx  = pf_la[3:0];
wire        pf_have = valid[pf_idx] && tags[pf_idx] == pf_la[14:4];

reg         busy = 0, filling = 0;
reg  [14:0] line = 0;
reg  [ 2:0] fcnt = 0;
(* ASYNC_REG = "TRUE" *) reg [1:0] ack_s = 0;

always @(posedge clk) begin
    ack_s <= { ack_s[0], ack };

    // follow the draw engine and pick the next line to read ahead
    if( obj_cs && la != last_la ) begin
        last_la <= la;
        if( la == last_la - 15'd1 ) begin
            dir_dn <= 1;
            pf_la  <= la - 15'd1;
        end else if( la == last_la + 15'd1 ) begin
            dir_dn <= 0;
            pf_la  <= la + 15'd1;
        end else begin                  // a new sprite: forwards unless flipped
            pf_la  <= dir_dn ? la - 15'd1 : la + 15'd1;
        end
        pf_pend <= 1;
    end

    if( !busy ) begin
        if( obj_cs && !hit ) begin              // demand miss first
            line    <= la;
            hr_addr <= BASE + { 12'd0, la, 5'd0 };
            req     <= ~req;
            busy    <= 1;
            valid[idx] <= 0;
        end else if( pf_pend && !(obj_cs && la != last_la) ) begin
            pf_pend <= 0;
            if( !pf_have && pf_idx != idx ) begin  // never evict the line being drawn
                line    <= pf_la;
                hr_addr <= BASE + { 12'd0, pf_la, 5'd0 };
                req     <= ~req;
                busy    <= 1;
                valid[pf_idx] <= 0;
            end
        end
    end else if( !filling ) begin
        if( ack_s[1] == req ) begin
            filling <= 1;
            fcnt    <= 0;
        end
    end else begin
        mem[ { line[3:0], fcnt } ] <= buf_data[ 32*fcnt +: 32 ];
        fcnt <= fcnt + 3'd1;
        if( fcnt == 3'd7 ) begin
            tags[ line[3:0] ]  <= line[14:4];
            valid[ line[3:0] ] <= 1;
            filling <= 0;
            busy    <= 0;
        end
    end
    if( rst ) begin
        valid   <= 0;
        pf_pend <= 0;
    end
end
endmodule

// HyperRAM scheduler (hr_clk domain). One Avalon master shared by:
//   - line-frame buffer: commands from or_lfb_bridge, 128-word bursts,
//     reads have a deadline (display line, H blank) -> highest priority
//   - PCM samples: 8-word read bursts (req/ack toggle)
//   - sprites:     32-word read bursts (req/ack toggle)
// For the two caches, the low byte of each word is one ROM byte.
// A pending cache request is always served, also after hr_rst.
module or_hr_sched(
    input              hr_clk,
    input              hr_rst,
    // client 0: PCM
    input              req0,
    input      [ 31:0] addr0,
    output reg         ack0 = 0,
    output reg [ 63:0] buf0 = 0,
    // client 1: sprites
    input              req1,
    input      [ 31:0] addr1,
    output reg         ack1 = 0,
    output reg [255:0] buf1 = 0,
    // client 2: line-frame buffer (from or_lfb_bridge, hr_clk side)
    input              lf_cmd_valid,
    input              lf_cmd_we,
    input      [ 31:0] lf_cmd_addr,
    output             lf_cmd_pop,
    input      [  8:0] lf_wr_level,     // words waiting in the write FIFO
    input      [ 17:0] lf_wr_data,      // { be[1:0], data[15:0] }
    output             lf_wr_pop,
    output     [ 15:0] lf_rd_data,
    output             lf_rd_push,
    // Avalon master
    output reg         hr_read = 0,
    output reg         hr_write = 0,
    output reg [ 31:0] hr_address = 0,
    output reg [  7:0] hr_burstcount = 0,
    output     [ 15:0] hr_writedata,
    output     [  1:0] hr_byteenable,
    input      [ 15:0] hr_readdata,
    input              hr_readdatavalid,
    input              hr_waitrequest
);
localparam [1:0] C_PCM=0, C_OBJ=1, C_LFR=2, C_LFW=3;
(* ASYNC_REG = "TRUE" *) reg [1:0] req0_s = 0, req1_s = 0;
reg        busy = 0;            // a burst is running
reg  [1:0] who  = 0;
reg  [7:0] cnt  = 0;            // beats done
wire       pend0 = req0_s[1] != ack0;
wire       pend1 = req1_s[1] != ack1;
wire       lf_rd_go = lf_cmd_valid && !lf_cmd_we;
wire       lf_wr_go = lf_cmd_valid &&  lf_cmd_we && lf_wr_level >= 9'd128;

assign lf_cmd_pop    = !busy && !hr_rst && (lf_rd_go || (!pend0 && !pend1 && lf_wr_go));
assign hr_writedata  = lf_wr_data[15:0];
assign hr_byteenable = hr_write ? lf_wr_data[17:16] : 2'b11;
assign lf_wr_pop     = hr_write && !hr_waitrequest;
assign lf_rd_data    = hr_readdata;
assign lf_rd_push    = busy && who == C_LFR && hr_readdatavalid;

always @(posedge hr_clk) begin
    req0_s <= { req0_s[0], req0 };
    req1_s <= { req1_s[0], req1 };
    if( hr_rst ) begin
        hr_read  <= 0;
        hr_write <= 0;
        busy     <= 0;
    end else if( !busy ) begin
        cnt <= 0;
        if( lf_rd_go ) begin                                    // frame buffer read
            who <= C_LFR; busy <= 1; hr_read <= 1;
            hr_address <= lf_cmd_addr; hr_burstcount <= 8'd128;
        end else if( pend0 ) begin                              // PCM
            who <= C_PCM; busy <= 1; hr_read <= 1;
            hr_address <= addr0; hr_burstcount <= 8'd8;
        end else if( pend1 ) begin                              // sprites
            who <= C_OBJ; busy <= 1; hr_read <= 1;
            hr_address <= addr1; hr_burstcount <= 8'd32;
        end else if( lf_wr_go ) begin                           // frame buffer write
            who <= C_LFW; busy <= 1; hr_write <= 1;
            hr_address <= lf_cmd_addr; hr_burstcount <= 8'd128;
        end
    end else begin
        if( hr_read && !hr_waitrequest ) hr_read <= 0;
        case( who )
            C_PCM: if( hr_readdatavalid ) begin
                buf0[ 8*cnt[2:0] +: 8 ] <= hr_readdata[7:0];
                cnt <= cnt + 8'd1;
                if( cnt == 8'd7 ) begin busy <= 0; ack0 <= req0_s[1]; end
            end
            C_OBJ: if( hr_readdatavalid ) begin
                buf1[ 8*cnt[4:0] +: 8 ] <= hr_readdata[7:0];
                cnt <= cnt + 8'd1;
                if( cnt == 8'd31 ) begin busy <= 0; ack1 <= req1_s[1]; end
            end
            C_LFR: if( hr_readdatavalid ) begin
                cnt <= cnt + 8'd1;
                if( cnt == 8'd127 ) busy <= 0;
            end
            C_LFW: if( !hr_waitrequest ) begin
                cnt <= cnt + 8'd1;
                if( cnt == 8'd127 ) begin busy <= 0; hr_write <= 0; end
            end
        endcase
    end
end
endmodule

// Bridge between jtframe_lfbuf_ddr's DDR port (core clock) and or_hr_sched.
// The controller issues 128-word bursts: one-cycle reads, or writes that
// hold ddram_we for 512 words in a row. Each 128-word write burst becomes
// one command; its data goes through a write FIFO. Read data comes back
// through a read FIFO and is presented with ddram_dout_ready.
module or_lfb_bridge #(parameter [31:0] BASE = 32'h0036_0000) (
    input              clk,
    input              rst,
    input              ddram_rd,
    input              ddram_we,
    input      [ 17:0] ddram_addr,      // word address in the frame buffer
    input      [ 15:0] ddram_din,
    input      [  1:0] ddram_be,
    output             ddram_busy,
    output     [ 15:0] ddram_dout,
    output             ddram_dout_ready,
    // hr_clk side
    input              hr_clk,
    input              hr_rst,
    output             lf_cmd_valid,
    output             lf_cmd_we,
    output     [ 31:0] lf_cmd_addr,
    input              lf_cmd_pop,
    output     [  8:0] lf_wr_level,
    output     [ 17:0] lf_wr_data,
    input              lf_wr_pop,
    input      [ 15:0] lf_rd_data,
    input              lf_rd_push
);
wire        cmd_full, wr_afull, rd_empty, cmd_empty;
wire [ 8:0] wr_wlevel;
reg  [ 6:0] beat = 0;
wire [18:0] cmd_out;
wire        wr_acc = ddram_we && !ddram_busy;
wire        rd_acc = ddram_rd && !ddram_busy;

// Busy only throttles the side that is active, so read data is never held
// back by a write FIFO that is still draining.
assign wr_afull   = wr_wlevel >= 9'd240;
assign ddram_busy = (ddram_we && (wr_afull || (beat == 0 && cmd_full))) ||
                    (ddram_rd && cmd_full);

always @(posedge clk) begin
    if( rst ) beat <= 0;
    else if( wr_acc ) beat <= beat + 7'd1;
end

or_afifo #(.DW(19),.AW(3)) u_cmd(
    .wclk   ( clk       ),
    .wrst   ( rst       ),
    .we     ( rd_acc || (wr_acc && beat == 0) ),
    .wdata  ( { ddram_we, ddram_addr } ),
    .wfull  ( cmd_full  ),
    .wlevel (           ),
    .rclk   ( hr_clk    ),
    .rrst   ( hr_rst    ),
    .re     ( lf_cmd_pop ),
    .rdata  ( cmd_out   ),
    .rempty ( cmd_empty ),
    .rlevel (           )
);
assign lf_cmd_valid = !cmd_empty;
assign lf_cmd_we    = cmd_out[18];
assign lf_cmd_addr  = BASE + { 14'd0, cmd_out[17:0] };

or_afifo #(.DW(18),.AW(8)) u_wr(
    .wclk   ( clk       ),
    .wrst   ( rst       ),
    .we     ( wr_acc    ),
    .wdata  ( { ddram_be, ddram_din } ),
    .wfull  (           ),
    .wlevel ( wr_wlevel ),
    .rclk   ( hr_clk    ),
    .rrst   ( hr_rst    ),
    .re     ( lf_wr_pop ),
    .rdata  ( lf_wr_data ),
    .rempty (           ),
    .rlevel ( lf_wr_level )
);

or_afifo #(.DW(16),.AW(8)) u_rd(
    .wclk   ( hr_clk    ),
    .wrst   ( hr_rst    ),
    .we     ( lf_rd_push ),
    .wdata  ( lf_rd_data ),
    .wfull  (           ),
    .wlevel (           ),
    .rclk   ( clk       ),
    .rrst   ( rst       ),
    .re     ( ddram_dout_ready ),
    .rdata  ( ddram_dout ),
    .rempty ( rd_empty  ),
    .rlevel (           )
);
assign ddram_dout_ready = !rd_empty && !ddram_busy;
endmodule

// Dual-clock FIFO, Gray-coded pointers, first-word-fall-through.
// Depth 2**AW. wlevel / rlevel are conservative fill levels on each side.
module or_afifo #(parameter DW=16, AW=8) (
    input               wclk,
    input               wrst,
    input               we,
    input      [DW-1:0] wdata,
    output              wfull,
    output     [AW:0]   wlevel,
    input               rclk,
    input               rrst,
    input               re,
    output     [DW-1:0] rdata,
    output              rempty,
    output     [AW:0]   rlevel
);
reg  [DW-1:0] mem[0:(2**AW)-1];
reg  [AW:0]   wbin = 0, wgray = 0, rbin = 0, rgray = 0;
(* ASYNC_REG = "TRUE" *) reg [AW:0] rgray_w1 = 0, rgray_w2 = 0;
(* ASYNC_REG = "TRUE" *) reg [AW:0] wgray_r1 = 0, wgray_r2 = 0;

function [AW:0] g2b( input [AW:0] g );
    integer i;
    begin
        g2b[AW] = g[AW];
        for( i=AW-1; i>=0; i=i-1 ) g2b[i] = g2b[i+1] ^ g[i];
    end
endfunction

wire [AW:0] rbin_w = g2b(rgray_w2);
wire [AW:0] wbin_r = g2b(wgray_r2);
assign wlevel = wbin - rbin_w;
assign wfull  = wlevel[AW];
assign rlevel = wbin_r - rbin;
assign rempty = rlevel == 0;
assign rdata  = mem[ rbin[AW-1:0] ];

wire [AW:0] wbin_nx = wbin + 1'd1;
always @(posedge wclk) begin
    rgray_w1 <= rgray; rgray_w2 <= rgray_w1;
    if( wrst ) begin
        wbin <= 0; wgray <= 0;
    end else if( we && !wfull ) begin
        mem[ wbin[AW-1:0] ] <= wdata;
        wbin  <= wbin_nx;
        wgray <= wbin_nx ^ (wbin_nx >> 1);
    end
end

wire [AW:0] rbin_nx = rbin + 1'd1;
always @(posedge rclk) begin
    wgray_r1 <= wgray; wgray_r2 <= wgray_r1;
    if( rrst ) begin
        rbin <= 0; rgray <= 0;
    end else if( re && !rempty ) begin
        rbin  <= rbin_nx;
        rgray <= rbin_nx ^ (rbin_nx >> 1);
    end
end
endmodule

// Byte-writable ROM with one synchronous read port. LANES = bytes per word.
// Write address is a byte address; byte k of a word lands on D[8k+7:8k].
module or_rom #(parameter AW=10, LANES=2) (
    input                    clk,
    input  [AW+$clog2(LANES)-1:0] wr_addr,
    input  [ 7:0]            wr_data,
    input                    wr_en,
    input  [AW-1:0]          rd_addr,
    output [8*LANES-1:0]     rd_data
);
localparam LB = $clog2(LANES);
genvar k;
generate
    for( k=0; k<LANES; k=k+1 ) begin : lane
        wire sel;
        if( LANES==1 ) begin : one
            assign sel = 1'b1;
        end else begin : many
            assign sel = wr_addr[LB-1:0] == k;
        end
        or_sdp8 #(.AW(AW)) u_ram(
            .clk   ( clk                    ),
            .waddr ( wr_addr[AW+LB-1:LB]    ),
            .wdata ( wr_data                ),
            .we    ( wr_en & sel            ),
            .raddr ( rd_addr                ),
            .q     ( rd_data[8*k+7:8*k]     )
        );
    end
endgenerate
endmodule

// Byte-writable ROM with two synchronous read ports. Port B is also the
// write port: b_busy flags the cycle after a write, when b_data is not valid.
module or_rom2 #(parameter AW=10, LANES=4) (
    input                    clk,
    input  [AW+$clog2(LANES)-1:0] wr_addr,
    input  [ 7:0]            wr_data,
    input                    wr_en,
    input  [AW-1:0]          a_addr,
    output [8*LANES-1:0]     a_data,
    input  [AW-1:0]          b_addr,
    output [8*LANES-1:0]     b_data,
    output reg               b_busy
);
localparam LB = $clog2(LANES);
initial b_busy = 0;
always @(posedge clk) b_busy <= wr_en;
wire [AW-1:0] bport = wr_en ? wr_addr[AW+LB-1:LB] : b_addr;
genvar k;
generate
    for( k=0; k<LANES; k=k+1 ) begin : lane
        or_tdp8 #(.AW(AW)) u_ram(
            .clk   ( clk                    ),
            .aaddr ( a_addr                 ),
            .qa    ( a_data[8*k+7:8*k]      ),
            .baddr ( bport                  ),
            .bdata ( wr_data                ),
            .bwe   ( wr_en && wr_addr[LB-1:0]==k ),
            .qb    ( b_data[8*k+7:8*k]      )
        );
    end
endgenerate
endmodule

// Simple dual port 8-bit RAM, one clock (infers RAMB36/RAMB18)
module or_sdp8 #(parameter AW=10) (
    input               clk,
    input      [AW-1:0] waddr,
    input      [ 7:0]   wdata,
    input               we,
    input      [AW-1:0] raddr,
    output reg [ 7:0]   q
);
(* ram_style = "block" *) reg [7:0] mem[0:(2**AW)-1];
always @(posedge clk) begin
    if( we ) mem[waddr] <= wdata;
    q <= mem[raddr];
end
endmodule

// True dual port 8-bit RAM, one clock: port A read only, port B read/write
module or_tdp8 #(parameter AW=10) (
    input               clk,
    input      [AW-1:0] aaddr,
    output reg [ 7:0]   qa,
    input      [AW-1:0] baddr,
    input      [ 7:0]   bdata,
    input               bwe,
    output reg [ 7:0]   qb
);
(* ram_style = "block" *) reg [7:0] mem[0:(2**AW)-1];
always @(posedge clk) qa <= mem[aaddr];
always @(posedge clk) begin
    if( bwe ) mem[baddr] <= bdata;
    qb <= mem[baddr];
end
endmodule

// jtframe-style "ok" for a BRAM with one cycle of read latency:
// ok is high while the address (and write strobe) seen one clock ago still
// matches the current request, so it drops in the same cycle the address
// changes and rises when the BRAM output belongs to the new address.
module or_okgen #(parameter AW=10) (
    input           clk,
    input           cs,
    input           we,
    input  [AW-1:0] addr,
    output          ok
);
reg [AW-1:0] addr_l = 0;
reg          cs_l = 0, we_l = 0;
always @(posedge clk) begin
    addr_l <= addr;
    cs_l   <= cs;
    we_l   <= we;
end
assign ok = cs & cs_l & (addr == addr_l) & (we == we_l);
endmodule

// Two readers sharing one synchronous BRAM read port, round robin.
// Each reader keeps the last word it was served; ok is high while its
// current address matches that word. Any write to the RAM drops both.
module or_arb2 #(parameter AW=10) (
    input               clk,
    input               inval,
    input      [AW-1:0] a_addr,
    output reg [15:0]   a_data,
    output              a_ok,
    input      [AW-1:0] b_addr,
    output reg [15:0]   b_data,
    output              b_ok,
    output     [AW-1:0] ram_addr,
    input      [15:0]   ram_q
);
reg          turn = 0, iss_b = 0, iss_v = 0;
reg [AW-1:0] iss_addr = 0, a_got = 0, b_got = 0;
reg          a_v = 0, b_v = 0;

assign ram_addr = turn ? b_addr : a_addr;
assign a_ok = a_v && a_addr == a_got;
assign b_ok = b_v && b_addr == b_got;

always @(posedge clk) begin
    turn     <= ~turn;
    iss_b    <= turn;
    iss_addr <= ram_addr;
    iss_v    <= ~inval;
    if( iss_v ) begin
        if( iss_b ) begin
            b_data <= ram_q; b_got <= iss_addr; b_v <= 1;
        end else begin
            a_data <= ram_q; a_got <= iss_addr; a_v <= 1;
        end
    end
    if( inval ) begin
        a_v <= 0;
        b_v <= 0;
    end
end
endmodule

// QNICE -> core clock domain transfer of single ROM bytes.
// QNICE side works on the falling edge of dn_clk (M2M device convention).
// While a byte is in flight, a new write is held off with dn_wait.
module or_dl_cdc(
    input             dn_clk,
    input             dn_we,
    input      [ 2:0] dn_idx,
    input      [19:0] dn_addr,
    input      [ 7:0] dn_data,
    output            dn_wait,

    input             clk,
    output reg        prog_we = 0,
    output reg [ 2:0] prog_idx = 0,
    output reg [19:0] prog_addr = 0,
    output reg [ 7:0] prog_data = 0
);
reg        ack = 0;    // core domain, declared first for the QNICE side synchroniser

// QNICE domain
reg        req = 0;
reg [30:0] hold = 0;
(* ASYNC_REG = "TRUE" *) reg [1:0] ack_s = 0;
wire       pending = req ^ ack_s[1];

assign dn_wait = dn_we & pending;

always @(negedge dn_clk) begin
    ack_s <= { ack_s[0], ack };
    if( dn_we && !pending ) begin
        hold <= { dn_idx, dn_addr, dn_data };
        req  <= ~req;
    end
end

// Core domain
(* ASYNC_REG = "TRUE" *) reg [1:0] req_s = 0;

always @(posedge clk) begin
    req_s   <= { req_s[0], req };
    prog_we <= 0;
    if( req_s[1] != ack ) begin
        ack       <= req_s[1];
        prog_we   <= 1;
        { prog_idx, prog_addr, prog_data } <= hold;  // stable for >= 2 clocks
    end
end
endmodule
