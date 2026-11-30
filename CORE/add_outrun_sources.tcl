# add_outrun_sources.tcl
#
# Adds the Out Run (jtoutrun) sources to the MiSTer2MEGA65 Vivado projects.
# Run it once from the CORE folder, for all board revisions at once:
#
#   cd CORE
#   vivado -mode batch -source add_outrun_sources.tcl
#
# or for the project that is open in the Vivado GUI (Tcl console):
#
#   source <path>/CORE/add_outrun_sources.tcl
#
# It is safe to run it more than once.

proc add_outrun_sources {} {
    set core [file normalize [get_property DIRECTORY [current_project]]]
    set fs   [get_filesets sources_1]

    set files {}
    # Out Run wrapper and macros
    lappend files $core/verilog/jtoutrun_m2m_defs.vh
    lappend files $core/verilog/jtoutrun_m2m.v
    # modified copies of jtframe modules (or_*.v), e.g. the ping-pong line-frame buffer
    foreach f [glob -nocomplain $core/verilog/or_*.v] { lappend files $f }
    # Jotego sources (copied from jtcores, see jotego/VERSION.txt)
    foreach pat {
        outrun/hdl/*.v
        s16/hdl/*.v
        s16b/hdl/*.v
        jt51/hdl/*.v
        jt8255/hdl/*.v
        fx68k/hdl/*.sv
        fx68k/hdl/*.mem
        jtframe/hdl/*.v
        jtframe/hdl/clocking/*.v
        jtframe/hdl/cpu/*.v
        jtframe/hdl/cpu/t80/*.vhd
        jtframe/hdl/ram/*.v
        jtframe/hdl/sdram/*.v
        jtframe/hdl/video/*.v
        jtframe/hdl/inc/*.inc
        outrun/*.inc
    } {
        foreach f [glob -nocomplain $core/jotego/$pat] { lappend files $f }
    }

    # only add what the project does not have yet
    set new {}
    foreach f $files {
        if {[llength [get_files -quiet -of_objects $fs $f]] == 0} { lappend new $f }
    }
    if {[llength $new] > 0} { add_files -norecurse -fileset $fs $new }

    # Macros for every Verilog file
    set_property file_type {Verilog Header} [get_files -of_objects $fs $core/verilog/jtoutrun_m2m_defs.vh]
    set_property is_global_include true     [get_files -of_objects $fs $core/verilog/jtoutrun_m2m_defs.vh]
    foreach f [get_files -quiet -of_objects $fs *.inc] {
        set_property file_type {Verilog Header} $f
    }

    # `include "jtframe_game_ports.inc" -> jtframe_common_ports.inc + mem_ports.inc
    set inc [list $core/verilog $core/jotego/jtframe/hdl/inc $core/jotego/outrun]
    set_property include_dirs $inc $fs
    if {[llength [get_filesets -quiet sim_1]]} { set_property include_dirs $inc [get_filesets sim_1] }

    # The M2M top level must stay the top
    puts "jtoutrun: [llength $new] files added to [current_project], top = [get_property top $fs]"
}

if {[catch {current_project} prj]} {
    # batch mode: open every board revision in turn
    set here [file dirname [file normalize [info script]]]
    foreach xpr {CORE-R3.xpr CORE-R4.xpr CORE-R5.xpr CORE-R6.xpr} {
        if {![file exists $here/$xpr]} continue
        open_project $here/$xpr
        add_outrun_sources
        close_project
    }
} else {
    add_outrun_sources
}
