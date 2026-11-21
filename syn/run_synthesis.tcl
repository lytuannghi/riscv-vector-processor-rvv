# =============================================================================
# Synthesis Script: run_synthesis.tcl
# Tool: Synopsys Design Compiler / Cadence Genus
# =============================================================================

set TOP_MODULE rvv_coprocessor_top

set RTL_FILES [list \
    ../rtl/core/rvv_csr.v \
    ../rtl/core/rvv_decoder.v \
    ../rtl/regfile/rvv_regfile.v \
    ../rtl/alu/rvv_alu.v \
    ../rtl/lsu/rvv_lsu.v \
    ../rtl/rvv_coprocessor_top.v \
]

read_verilog $RTL_FILES
current_design $TOP_MODULE
link

source rvv_timing.sdc

compile_ultra -gate_clock -no_autoungroup

report_timing -delay max -max_paths 10 > reports/timing_report.txt
report_area -hierarchy > reports/area_report.txt
report_power > reports/power_report.txt

write -format verilog -hierarchy -output netlist/${TOP_MODULE}_syn.v
