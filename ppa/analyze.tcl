read_liberty build/ppa/typ.lib
read_verilog build/ppa/$::env(mode).v
link_design int8_accel
create_clock -period 10 [get_ports clk]
set_input_delay 0.2 -clock clk [get_ports {in_valid in_last activation* weights* bias* shift* relu out_ready rst_n}]
set_output_delay 0.2 -clock clk [all_outputs]
set_input_transition 0.05 [get_ports {in_valid in_last activation* weights* bias* shift* relu out_ready rst_n}]
set_load 5 [all_outputs]
set_power_activity -input -activity 0.1 -duty 0.5
report_checks -path_delay max -digits 5
report_power -digits 6
