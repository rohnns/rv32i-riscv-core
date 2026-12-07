# Usage: vivado -mode batch -source fpga/basys3/build.tcl [-tclargs project]
set board_dir [file dirname [file normalize [info script]]]
set root [file normalize [file join $board_dir ../..]]
set out [file join $root build vivado]
set project_file [file join $out basys3.xpr]
if {[file exists $project_file]} {
    open_project $project_file
} else {
    create_project basys3 $out -part xc7a35tcpg236-1
    add_files -norecurse [glob [file join $root rtl *.v]]
    add_files -norecurse [file join $board_dir basys3_top.v]
    set image [file join $root firmware demo.mem]
    add_files -norecurse $image
    set_property file_type {Memory Initialization Files} [get_files $image]
    add_files -fileset constrs_1 -norecurse [file join $board_dir basys3.xdc]
    set_property top basys3_top [current_fileset]
    update_compile_order -fileset sources_1
}
if {[llength $argv] && [lindex $argv 0] eq "project"} { return }

if {[get_property STATUS [get_runs synth_1]] ne "Not started"} { reset_run synth_1 }
launch_runs synth_1 -jobs 4
wait_on_run synth_1
if {[get_property PROGRESS [get_runs synth_1]] ne "100%"} { error "Synthesis failed" }
launch_runs impl_1 -to_step write_bitstream -jobs 4
wait_on_run impl_1
if {[get_property PROGRESS [get_runs impl_1]] ne "100%"} { error "Implementation failed" }
open_run impl_1
report_timing_summary -file [file join $out timing.rpt]
report_utilization -file [file join $out utilization.rpt]
foreach delay_type {max min} {
    set path [get_timing_paths -delay_type $delay_type -max_paths 1]
    if {![llength $path] || [get_property SLACK $path] < 0} {
        error "Review $delay_type timing in $out/timing.rpt before programming the board"
    }
}
puts "Bitstream: [file join [get_property DIRECTORY [get_runs impl_1]] basys3_top.bit]"
