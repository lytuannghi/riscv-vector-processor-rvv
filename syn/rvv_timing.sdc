###############################################################################
# File: rvv_timing.sdc
# Module: rvv_coprocessor_top
# Target Frequency: 300.0 MHz (3.333 ns Period)
# Technology: SkyWater 130nm HD Standard Cell Library (typical 1.80V, 25C)
###############################################################################

# Primary Core Clock Definition
create_clock -name clk -period 3.333 -waveform {0.000 1.666} [get_ports clk]

# Clock Uncertainty & Jitter
set_clock_uncertainty -setup 0.120 [get_clocks clk]
set_clock_uncertainty -hold  0.040 [get_clocks clk]
set_clock_transition 0.060 [get_clocks clk]

# Input Delays (Scalar CPU interface & AXI4 bus)
set_input_delay -clock clk -max 1.000 [get_ports {inst* rs1_val* m_axi_*ready m_axi_r*}]
set_input_delay -clock clk -min 0.200 [get_ports {inst* rs1_val* m_axi_*ready m_axi_r*}]

# Output Delays
set_output_delay -clock clk -max 1.000 [get_ports {rd_val* core_* m_axi_aw* m_axi_w* m_axi_ar*}]
set_output_delay -clock clk -min 0.150 [get_ports {rd_val* core_* m_axi_aw* m_axi_w* m_axi_ar*}]

# Environmental Constraints & Driving Cells
set_driving_cell -lib_cell INVX4 [get_ports {inst* rs1_val* m_axi_r*}]
set_load -pin_load 0.020 [get_ports {rd_val* core_* m_axi_*}]
