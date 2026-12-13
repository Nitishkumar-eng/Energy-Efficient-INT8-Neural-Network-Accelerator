set base /work/results/nangate45/int8_accel/base/6_final
read_liberty /work/gates.lib
read_db $base.odb
read_sdc $base.sdc
set_propagated_clock [all_clocks]
read_spef $base.spef
report_checks -path_delay max -digits 4
report_checks -path_delay min -digits 4
report_worst_slack -max
report_worst_slack -min
report_tns
read_vcd -scope tb/dut /work/gate.vcd
report_activity_annotation
report_power -digits 6
