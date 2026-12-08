set_units -time ns

# Clock constraint
set clock_period 10.65
create_clock [get_pins {pll/CLK}] -name clk -period $clock_period

# Clock uncertainty
set_clock_uncertainty 0.5 [get_clocks clk]

# Assumed I/O timing budget: 10% of clock period
set io_pct 0.10
set input_delay_value [expr $clock_period * $io_pct]
set output_delay_value [expr $clock_period * $io_pct]

# Input delay for processor reset
set_input_delay $input_delay_value \
    -clock [get_clocks clk] [get_ports reset]

# Assumed output delay for DAC output
set_output_delay $output_delay_value \
    -clock [get_clocks clk] [get_ports OUT]
