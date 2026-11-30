/*  jtoutrun_m2m.v

    MiSTer2MEGA65 top level for Jotego's Out Run core (jtoutrun_game).

    This replaces the jtframe-generated jtoutrun_game_sdram.v: every SDRAM bus
    from cfg/mem.yaml is served from FPGA block RAM, except the Sega PCM
    samples, which come from HyperRAM through a small cache (stage 2).
    Sprites are still stubbed (stage 3).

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

    // HyperRAM (hr_clk domain, Avalon MM, 16-bit words). PCM samples only.
    // The M2M loader stores one ROM byte per 16-bit word (in bits 7:0).
    input             hr_clk,
    input             hr_rst,
    output            hr_read,
    output     [31:0] hr_address,
    output     [ 7:0] hr_burstcount,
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
    .obj_ok     ( obj_ok    )
);

// ---------------------------------------------------------------------------
// PCM samples from HyperRAM (stage 2) through a small line cache
// ---------------------------------------------------------------------------
or_pcm_hr #(.BASE(32'h0020_0000)) u_pcmhr(   // = C_HMAP_PCM (x"0200") * 4096 words
    .clk             ( clk              ),
    .rst             ( rst              ),
    .pcm_cs          ( pcm_cs           ),
    .pcm_addr        ( pcm_addr         ),
    .pcm_data        ( pcm_data         ),
    .pcm_ok          ( pcm_ok           ),
    .hr_clk          ( hr_clk           ),
    .hr_rst          ( hr_rst           ),
    .hr_read         ( hr_read          ),
    .hr_address      ( hr_address       ),
    .hr_burstcount   ( hr_burstcount    ),
    .hr_readdata     ( hr_readdata      ),
    .hr_readdatavalid( hr_readdatavalid ),
    .hr_waitrequest  ( hr_waitrequest   )
);

// ---------------------------------------------------------------------------
// Stage 3 stub
// ---------------------------------------------------------------------------
// Sprites: nibble 0xF ends a sprite line and is never drawn, so all ones
// makes every sprite finish immediately without drawing anything
assign obj_data = 32'hffff_ffff;
assign obj_ok   = 1'b1;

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

// Sega PCM sample reader: 64 lines x 8 bytes, direct mapped on pcm_addr[8:3].
// A miss sends the line address to the HyperRAM clock domain (toggle
// handshake), which reads one 8-word burst and hands the 8 bytes back.
// pcm_ok stays low until the requested byte is in the cache; the PCM clock
// enable (jtframe_gated_cen) pauses meanwhile and catches up afterwards.
module or_pcm_hr #(parameter [31:0] BASE = 32'h0020_0000) (
    input             clk,
    input             rst,
    input             pcm_cs,
    input      [18:0] pcm_addr,
    output     [ 7:0] pcm_data,
    output            pcm_ok,

    input             hr_clk,
    input             hr_rst,
    output reg        hr_read = 0,
    output reg [31:0] hr_address = 0,
    output     [ 7:0] hr_burstcount,
    input      [15:0] hr_readdata,
    input             hr_readdatavalid,
    input             hr_waitrequest
);
assign hr_burstcount = 8'd8;

// ---------------- core clock domain ----------------
(* ram_style = "distributed" *) reg [7:0] mem[0:511];
reg  [ 9:0] tags[0:63];
reg  [63:0] valid = 0;
wire [ 5:0] idx = pcm_addr[8:3];
wire        hit = valid[idx] && tags[idx] == pcm_addr[18:9];

assign pcm_data = mem[pcm_addr[8:0]];
assign pcm_ok   = pcm_cs & hit;

reg         req = 0, busy = 0, filling = 0;
reg  [15:0] line = 0;                       // pcm_addr[18:3] of the line being fetched
reg  [ 2:0] fcnt = 0;
reg         ack;                            // hr domain, declared here for the synchroniser
(* ASYNC_REG = "TRUE" *) reg [1:0] ack_s = 0;
reg  [63:0] hr_buf;                         // hr domain

// A request in flight is always completed (also across a core reset), so the
// req/ack toggles can never pair a new request with an old burst.
always @(posedge clk) begin
    ack_s <= { ack_s[0], ack };
    if( !busy ) begin
        if( pcm_cs && !hit ) begin
            line <= pcm_addr[18:3];
            req  <= ~req;
            busy <= 1;
            valid[idx] <= 0;
        end
    end else if( !filling ) begin
        if( ack_s[1] == req ) begin         // burst done, hr_buf is stable
            filling <= 1;
            fcnt    <= 0;
        end
    end else begin
        mem[ { line[5:0], fcnt } ] <= hr_buf[ 8*fcnt +: 8 ];
        fcnt <= fcnt + 3'd1;
        if( fcnt == 3'd7 ) begin
            tags[ line[5:0] ]  <= line[15:6];
            valid[ line[5:0] ] <= 1;
            filling <= 0;
            busy    <= 0;
        end
    end
    if( rst ) valid <= 0;                   // reset empties the cache
end

// ---------------- HyperRAM clock domain ----------------
(* ASYNC_REG = "TRUE" *) reg [1:0] req_s = 0;
reg        reading = 0;
reg  [2:0] rcnt = 0;
initial ack = 0;

always @(posedge hr_clk) begin
    req_s <= { req_s[0], req };
    if( hr_rst ) begin
        hr_read <= 0;                       // a pending request is served after the reset
        reading <= 0;
    end else begin
        if( hr_read && !hr_waitrequest ) hr_read <= 0;
        if( !reading && !hr_read && req_s[1] != ack ) begin
            hr_address <= BASE + { 13'd0, line, 3'd0 };  // line is stable while req is pending
            hr_read    <= 1;
            reading    <= 1;
            rcnt       <= 0;
        end
        if( reading && hr_readdatavalid ) begin
            hr_buf[ 8*rcnt +: 8 ] <= hr_readdata[7:0];
            rcnt <= rcnt + 3'd1;
            if( rcnt == 3'd7 ) begin
                reading <= 0;
                ack     <= req_s[1];
            end
        end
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
