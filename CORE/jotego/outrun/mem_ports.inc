`ifdef JTFRAME_SRAM
    output    [16:0]  sram_addr,
    output    [15:0]  sram_din,
    input     [15:0]  sram_dout,
    output            sram_wen,
    output    [ 1:0]  sram_dsn,
    input             sram_ok,
`endif
    input cen_pcm, // 7999999 = 50318176*7851/49381 Hz 
    input cen_fm2, cen_fm, // 4000000 = 50318176*5123/64445 Hz 

    // Audio channels
    output mute,
    output signed [15:0] fm_l,
    output signed [15:0] fm_r,output signed [15:0] pcm_l,
    output signed [15:0] pcm_r,
    // Memory ports
`ifdef JTFRAME_SDRAM_XL
    input   [23:0]  prog_addr,
`elsif JTFRAME_SDRAM_LARGE
    input   [22:0]  prog_addr,
`else
    input   [21:0]  prog_addr,
`endif
    input   [ 7:0]  prog_data,
    input           prog_we,
    input   [ 1:0]  prog_ba,
`ifdef JTFRAME_SDRAM_XL
    input   [26:0]  ioctl_addr,
`else
    input   [25:0]  ioctl_addr,
`endif
    input           prom_we,
`ifdef JTFRAME_HEADER
    input           header,
`endif
`ifdef JTFRAME_IOCTL_RD
    input           ioctl_wr,
    output   [ 7:0] ioctl_din,
    input    [ 7:0] ioctl_dout, `endif
    input           ioctl_ram,
    input           ioctl_cart,
    // Explicit ports
    output   [14:1] rd0_addr,
    input   [15:0] rd0_data,
    input   [15:0] rd1_data,
    output   [14:1] nvram_addr,
    output   [15:0] nvram_din,
    input   [15:0] nvram_dout,
    input   [15:0] wram_dout,
    output    gfx_cs,
    output   [14:1] rd1_addr,
    output   [1:0] nvram_we,
    // Buses to BRAM

    
    
    output   [ 1:0] wram_we, // Dual port for wram
    
    // Buses to SDRAM
    input    [15:0] xram_data,
    output          xram_cs,
    output   [15:1] xram_addr,
    output          xram_we,
    output   [15:0] xram_din,
    output   [ 1:0] xram_dsn,
    input           xram_ok,

    input    [15:0] subram_data,
    output          subram_cs,
    output   [14:1] subram_addr,
    output          subram_we,
    output   [15:0] subram_din,
    output   [ 1:0] subram_dsn,
    input           subram_ok,

    input    [15:0] main_data,
    output          main_cs,
    output   [18:1] main_addr,
    input           main_ok,

    input    [15:0] map1_data,
    output   [15:1] map1_addr,
    input           map1_ok,

    input    [15:0] map2_data,
    output   [15:1] map2_addr,
    input           map2_ok,

    input    [15:0] subrom_data,
    output          subrom_cs,
    output   [18:1] subrom_addr,
    input           subrom_ok,

    input    [ 7:0] snd_data,
    output          snd_cs,
    output   [15:0] snd_addr,
    input           snd_ok,

    input    [ 7:0] pcm_data,
    output          pcm_cs,
    output   [18:0] pcm_addr,
    input           pcm_ok,

    input    [31:0] char_data,
    output   [13:2] char_addr,
    input           char_ok,

    input    [31:0] scr1_data,
    output   [17:2] scr1_addr,
    input           scr1_ok,

    input    [31:0] scr2_data,
    output   [17:2] scr2_addr,
    input           scr2_ok,

    input    [31:0] obj_data,
    output          obj_cs,
    output   [19:2] obj_addr,
    input           obj_ok
