current_design int8_accel
create_clock -name core -period 10.0 [get_ports clk]
set_clock_uncertainty 0.10 [get_clocks core]
set_input_delay 0.5 -clock core [all_inputs -no_clocks]
set_output_delay 0.5 -clock core [all_outputs]
