// jtoutrun_m2m_defs.vh
//
// Verilog macros for building jtoutrun under Vivado for the MEGA65.
// Taken from "jtframe cfgstr outrun -t mister" (jtcores, see jotego/VERSION.txt)
// with the MiSTer-only parts removed:
//   - JTFRAME_LF_BUFFER is defined (stage 3), as on MiSTer: the sprite layer
//     goes through the line-frame buffer, stored in HyperRAM. Without it the
//     sprite engine cannot finish the busiest lines at ~50 MHz.
//   - NODEC is defined: Out Run Rev B is not encrypted, so the FD1089/FD1094
//     decoders and their 8 kB key PROM are left out (saves BRAM).
//
// Added to the Vivado project as a "global include" so every Verilog file sees it.

`ifndef JTOUTRUN_M2M_DEFS
`define JTOUTRUN_M2M_DEFS

`define OUTRUN
`define CORENAME "JTOUTRUN"
`define NODEC

`define JTFRAME_MEMGEN
`define JTFRAME_CLK48
`define JTFRAME_MCLK        50318176
`define JTFRAME_PXLCLK      6
`define JTFRAME_COLORW      5
`define JTFRAME_BUTTONS     4
`define JTFRAME_WIDTH       9'd320
`define JTFRAME_HEIGHT      9'd224
`define JTFRAME_STEREO
`define JTFRAME_SIGNED_SND
`define JTFRAME_STATUS
`define JTFRAME_IOCTL_RD    32768
`define JTFRAME_NOMULTIWAY
`define JTFRAME_RELEASE

// line-frame buffer for objects (stage 3)
`define JTFRAME_LF_BUFFER
`define JTFRAME_LF_VW       8
`define JTFRAME_LF_HW       9

// ROM regions of the jtframe download image (used by localparams in the core)
`define JTFRAME_HEADER      16
`define JTFRAME_BA1_START   'h060000
`define SND_START           'h0C0000
`define PCM_START           'h0D0000
`define JTFRAME_BA2_START   'h130000
`define JTFRAME_BA3_START   'h170000
`define ROAD_START          'h270000
`define JTFRAME_PROM_START  'h298000
`define FD1089_START        'h29A000

`endif
