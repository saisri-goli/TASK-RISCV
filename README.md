# TASK 17: Constraint Derivation and Static Timing Analysis (STA)

## VSDBabySoC | RVMYTH | SKY130

**Design:** VSDBabySoC  
**Technology:** SkyWater SKY130  
**Timing Library:** `sky130_fd_sc_hd__tt_025C_1v80.lib`  
**STA Tool:** OpenSTA 2.3.0  
**Simulation Tools:** Icarus Verilog and GTKWave  
**Synthesis Tool:** Yosys  
**Objective:** Derive the actual clock period, develop custom timing constraints, analyze the critical path, and determine the minimum passing clock period.

---
# Task Procedure 
<img width="1021" height="1600" alt="WhatsApp Image 2026-12-07 at 22 19 32" src="https://github.com/user-attachments/assets/90c0167a-36b8-40fd-a9aa-4b1838c45217" />

# 1. STEP 1 – BASELINE PRE-SYNTHESIS SIMULATION

## 1.1 Objective

Run the VSDBabySoC pre-synthesis simulation using Icarus Verilog and inspect the generated waveform using GTKWave.

The purpose is to understand the behavior of the design before synthesis and observe the clock, reset, and DAC interface signals.

## 1.2 Commands Used

Navigate to the project directory:

```bash
cd ~/soc_task/VSDBabySoC
```

Run the pre-synthesis simulation:

```bash
make pre_synth_sim
```
Open the waveform:

```bash
gtkwave output/pre_synth_sim/pre_synth_sim.vcd
```

## 1.3 Signals Observed

The following signals were selected in GTKWave:

| Signal | Description |
|---|---|
| `REF` | Reference clock supplied to the PLL |
| `CLK` | Internal PLL-generated clock driving the processor core |
| `reset` | Processor reset signal |
| `RV_TO_DAC[9:0]` | 10-bit digital input to the DAC |
| `OUT` | Analog DAC output |

## 1.5 Simulation Output

The generated VCD waveform was inspected using GTKWave.

**Screenshot 1 – Pre-Synthesis Waveform**
<img width="1607" height="720" alt="waveform" src="https://github.com/user-attachments/assets/77435c12-e5bf-4b03-bfbd-53961f5235a8" />
*The waveform snapshot should show REF, internal CLK, reset, RV_TO_DAC[9:0], and OUT.*

---

# 2. STEP 2 – CLOCK DERIVATION, CUSTOM SDC AND OPENSTA

## 2.1 Objective

The original SDC file constrains the PLL output clock at 11 ns.

The objective of this step is to:

1. Derive the actual clock period from the testbench and behavioral PLL.
2. Understand the original SDC constraint.

## 2.2 Deriving the Actual Clock Period

**Screenshot 2 – Handwritten Clock Calculations**
<img width="1600" height="1552" alt="WhatsApp Image 2026-12-08 at 15 56 26" src="https://github.com/user-attachments/assets/098f7efe-510c-488a-866a-c8b0feb990d7" />

## verifying using gtkwave
<img width="1607" height="372" alt="clk calc" src="https://github.com/user-attachments/assets/71eba987-4828-4704-a79a-49047fc78bcd" />

## Calculation from gtkwave 

### Practical Clock Period Calculation (GTKWave)

From the pre-synthesis simulation waveform, the following cursor readings were observed:

- Marker Time = 1060404 ps
- Cursor Time = 1096800 ps

**Clock Period Calculation:**

$$
\[
T_{CLK}=T_2-T_1
\]
$$

$$
\[
=1096800-1060404
\]
$$

$$
\[
=36396\ ps
\]
$$

$$
\[
\boxed{T_{CLK}=36.396\ ns}
\]
$$

**Practical Clock Frequency:**

$$
\[
F_{CLK}=\frac{1}{T_{CLK}}
\]
$$

$$
\[
=\frac{1}{36.396\times10^{-9}}
\]
$$

$$
\[
\boxed{F_{CLK}=27.476\ MHz}
\]
$$

## Clock Summary 

| Parameter | Theoretical Value | Practical Value (GTKWave) |
|---|---:|---:|
| Clock Period (`T_CLK`) | 35.416 ns | 36.396 ns |
| Clock Frequency (`F_CLK`) | 28.235 MHz | 27.476 MHz |

---

## 2.3 Understanding the Original SDC

**File:** `src/sdc/vsdbabysoc_synthesis.sdc`

```tcl
set_units -time ns
create_clock [get_pins {pll/CLK}] -name clk -period 11
```

### Explanation

| SDC command | Purpose |
|---|---|
| `set_units -time ns` | Sets the timing unit to nanoseconds |
| `get_pins {pll/CLK}` | Selects the PLL clock output pin |
| `create_clock` | Defines the clock for STA |
| `-name clk` | Assigns the clock name |
| `-period 11` | Specifies an 11 ns clock period |

The target frequency is:

$$
\[
f=\frac{1}{11\ ns}
\]
$$

$$
\[
f\approx90.91\ MHz
\]
$$

The original SDC contains only a clock definition. It does not explicitly specify clock uncertainty, input delays, or output delays.

---

## 2.4 Synthesis and Gate-Level Netlist

Before running STA, the RTL design was synthesized using:

```bash
make synth
```

The synthesis process uses Yosys and the SKY130 standard-cell library through the OpenLane Docker environment.

Generated files:

```text
output/
└── synth/
    ├── vsdbabysoc.synth.v
    └── synth.log
```

- `vsdbabysoc.synth.v` – Technology-mapped gate-level netlist.
- `synth.log` – Synthesis log and cell statistics.

The synthesized netlist contains SKY130 standard cells, including flip-flops, inverters, NAND gates, and other combinational logic cells.

## 2.5 Initial STA with the Original SDC

The STA configuration loads the timing libraries, reads the synthesized netlist, links the design, and applies the original SDC.

**Command:**

```bash
make sta
```

The initial STA report identified the following setup path:

| Parameter | Result |
|---|---:|
| Clock period | 11 ns |
| Startpoint | `_9532_` |
| Endpoint | `_10034_` |
| Path group | `clk` |
| Path type | `max` |
| Data arrival time | 10.01 ns |
| Data required time | 10.87 ns |
| WNS / setup slack | +0.86 ns |

**Screenshot 3 – Initial STA Report**

<img width="1063" height="800" alt="sta first" src="https://github.com/user-attachments/assets/96e63564-d4ab-4992-99b7-8e2cbe9605b5" />


The slack is:

$$
\[
Slack=Required\ Time-Arrival\ Time
\]
$$

$$
\[
Slack=10.87-10.01
\]
$$

$$
\[
\boxed{Slack=+0.86\ ns}
\]
$$

A positive slack indicates that the reported setup path meets the 11 ns timing constraint.

---

## 2.6 Custom SDC Constraints

After understanding the original SDC file and its 11 ns clock constraint, a custom SDC file was created to define the timing constraints for the VSDBabySoC design.

**File:** `src/sdc/vsdbabysoc_task17.sdc`

### Custom SDC File

```tcl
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
```

### Explanation of Custom SDC Constraints

| SDC command | Purpose |
|---|---|
| `set_units -time ns` | Sets the timing unit to nanoseconds. |
| `set clock_period 10.65` | Defines the clock period used for the custom STA analysis as 10.65 ns. |
| `create_clock` | Creates the clock constraint at the PLL output pin `pll/CLK`. |
| `set_clock_uncertainty 0.5` | Adds an assumed clock uncertainty of 0.5 ns. |
| `set io_pct 0.10` | Defines the assumed I/O timing budget as 10% of the clock period. |
| `set_input_delay` | Applies the calculated input delay to the `reset` input port. |
| `set_output_delay` | Applies the calculated output delay to the `OUT` output port. |

### I/O Delay Calculation

The input and output delays are assumed to be 10% of the selected clock period.

Given:

$$
\[
T_{CLK}=10.65\ ns
\]
$$

$$
\[
I/O\ Delay=10.65\times0.10
\]
$$

$$
\[
\boxed{I/O\ Delay=1.065\ ns}
\]
$$

Therefore:

- Input delay for `reset` = **1.065 ns**
- Output delay for `OUT` = **1.065 ns**
- Clock uncertainty = **0.5 ns**

These I/O delays and clock uncertainty are assumed timing constraints used for the custom STA analysis.

---

### Custom STA Configuration

The custom STA configuration file loads the required timing libraries, reads the synthesized gate-level netlist, links the design, reads the custom SDC file, and generates timing reports.

**File:** `src/script/sta_task17.conf`

```tcl
read_liberty -min ./lib/sky130_fd_sc_hd__tt_025C_1v80.lib
read_liberty -max ./lib/sky130_fd_sc_hd__tt_025C_1v80.lib
read_liberty -min ./lib/avsdpll.lib
read_liberty -max ./lib/avsdpll.lib
read_liberty -min ./lib/avsddac.lib
read_liberty -max ./lib/avsddac.lib

read_verilog ../output/synth/vsdbabysoc.synth.v
link_design vsdbabysoc

read_sdc ./sdc/vsdbabysoc_task17.sdc

report_checks
report_checks -path_delay max
report_worst_slack -max
report_checks -from [get_ports reset] -path_delay max
report_checks -to [get_ports OUT] -path_delay max
report_checks -path_delay max -fields {slew cap fanout input_pins}
```

### Explanation of STA Configuration Commands

| Command | Purpose |
|---|---|
| `read_liberty -min` | Loads the timing library for minimum-delay analysis. |
| `read_liberty -max` | Loads the timing library for maximum-delay analysis. |
| `read_verilog` | Reads the synthesized gate-level netlist. |
| `link_design` | Links the netlist with the loaded timing libraries. |
| `read_sdc` | Reads the custom timing constraints. |
| `report_checks` | Reports timing paths. |
| `report_checks -path_delay max` | Reports maximum-delay timing paths for setup analysis. |
| `report_worst_slack -max` | Reports the worst setup slack. |
| `report_checks -from [get_ports reset]` | Reports timing paths starting from the `reset` input port. |
| `report_checks -to [get_ports OUT]` | Reports timing paths ending at the `OUT` output port. |
| `-fields {slew cap fanout input_pins}` | Includes slew, capacitance, fanout, and input-pin information in the timing report. |

The custom STA configuration is used to examine the overall timing paths, worst setup slack, reset input paths, DAC output paths, and additional electrical characteristics such as slew, capacitance, and fanout.

### Custom STA Output – Maximum Delay Path Analysis

After applying the custom SDC constraints and running the custom STA configuration, the maximum-delay setup path was analyzed using OpenSTA.

**Screenshot – Custom STA Maximum Delay Report**

<img width="982" height="777" alt="comments sta" src="https://github.com/user-attachments/assets/1d0e2378-5e8f-404b-9262-fabb317242c8" />


### Timing Report Analysis

The reported path is a register-to-register setup path.

| Parameter | Observed Result |
|---|---:|
| Path Type | max |
| Clock Period | 10.65 ns |
| Startpoint | `_9532_` |
| Endpoint | `_10034_` |
| Data Arrival Time | 10.01 ns |
| Data Required Time | 10.02 ns |
| Clock Uncertainty | 0.50 ns |
| Setup Slack | +0.01 ns |

### Critical Path Details

The data path reported by OpenSTA passes through the following cells:

1. **Startpoint:** Flip-flop `_9532_` (`sky130_fd_sc_hd__dfxtp_1`), launching the data from its Q output.
2. **Combinational logic:** Inverter `_8103_` (`sky130_fd_sc_hd__clkinv_1`).
3. **Combinational logic:** Gate `_8106_` (`sky130_fd_sc_hd__o211ai_1`).
4. **Endpoint:** Flip-flop `_10034_` (`sky130_fd_sc_hd__dfxtp_1`), receiving the data at its D input.

### Setup Slack Calculation

The setup slack is calculated as:

$$
\[
Slack = Required\ Time - Arrival\ Time
\]
$$

$$
\[
Slack = 10.02 - 10.01
\]
$$

$$
\[
\boxed{Slack = +0.01\ ns}
\]
$$

The positive slack of **0.01 ns** indicates that the reported setup path meets the 10.65 ns clock constraint. However, the timing margin is very small, meaning the path is close to the setup timing limit.

### Slew and Capacitance Observation

The timing report was also generated with additional electrical information using:

```tcl
report_checks -path_delay max -fields {slew cap fanout input_pins}
```

The report provides the following information for the cells and nets along the timing path:

- **Capacitance:** Load capacitance associated with the reported path elements.
- **Slew:** Transition time of the signal at each point in the path.
- **Delay:** Delay contributed by the individual cells.
- **Fanout:** Number of loads driven by a net.
- **Input pins:** Identifies the input pins through which the signal propagates.

These additional parameters help examine the electrical characteristics of the critical path along with its timing performance.

---

## 2.9 Clock Period Sweep and Minimum Passing Period

The clock period was varied to observe the effect on worst negative slack (WNS).

The preliminary sweep results are:

| Clock period | WNS | Timing status |
|---:|---:|---|
| 15 ns | +4.36 ns | PASS |
| 12 ns | +1.36 ns | PASS |
| 11 ns | +0.36 ns | PASS |
| 10.65 ns | +0.01 ns | PASS |
| 10.64 ns | 0.00 ns / reported violation | FAIL |
| 10.5 ns | -0.14 ns | FAIL |

**Note:** These values are the reported register-to-register timing results from the clock/uncertainty sweep. The reset input path was subsequently checked with the assumed input delay at 10.65 ns and had +8.98 ns slack. The DAC output path was not available for timing analysis. The final boundary should be confirmed using the same final custom SDC before claiming complete I/O timing closure.

### WNS versus Clock Period

The results show that reducing the clock period reduces the available setup timing margin.

At 10.65 ns, the reported WNS is +0.01 ns. At 10.5 ns, the reported WNS is negative.

Therefore, based on the tested period values:

$$
\[
\boxed{T_{min}=10.65\ ns}
\]
$$

The corresponding maximum frequency is:

$$
\[
f_{max}=\frac{1}{10.65\ ns}
\]
$$

$$
\[
\boxed{f_{max}\approx93.90\ MHz}
\]
$$

**Screenshot 5 – Clock Period Sweep**

<img width="1600" height="1546" alt="image" src="https://github.com/user-attachments/assets/5869ebbb-12d4-4db0-bd2c-1dab0abca926" />


### Clock Period Analysis – Timing Violation and Minimum Passing Period

To understand the timing limit of the design, the clock period was varied and the worst setup slack was observed for the critical register-to-register path.

The critical path remains the same in both reports:

- **Startpoint:** `_9532_`
- **Endpoint:** `_10034_`
- **Data arrival time:** 10.01 ns

#### Case 1: Clock Period = 10.50 ns

**STA Report at 10.50 ns**

<img width="726" height="717" alt="10 5 clk" src="https://github.com/user-attachments/assets/b3eb6ea5-721f-485c-9cb3-21dd9b2e888d" />


| Parameter | Result |
|---|---:|
| Clock Period | 10.50 ns |
| Data Arrival Time | 10.01 ns |
| Data Required Time | 9.87 ns |
| Clock Uncertainty | 0.50 ns |
| Library Setup Time | 0.13 ns |
| Worst Slack | -0.14 ns |
| Timing Status | Violated |

**Slack Calculation:**

$$
\[
Slack = Required\ Time - Arrival\ Time
\]
$$

$$
\[
Slack = 9.87 - 10.01
\]
$$

$$
\[
\boxed{Slack = -0.14\ ns}
\]
$$

The negative slack indicates a setup timing violation. The data arrives later than the required time, so the critical path does not meet the 10.50 ns clock constraint.

#### Case 2: Clock Period = 10.64 ns

**STA Report at 10.64 ns**

<img width="712" height="712" alt="10 64" src="https://github.com/user-attachments/assets/d5d5b0c4-9686-47aa-99b9-9e988afc0dde" />


| Parameter | Result |
|---|---:|
| Clock Period | 10.64 ns |
| Data Arrival Time | 10.01 ns |
| Data Required Time | 10.01 ns |
| Clock Uncertainty | 0.50 ns |
| Library Setup Time | 0.13 ns |
| Worst Slack | -0.00 ns |
| Timing Status | At the Timing Boundary |

**Slack Calculation:**

$$
\[
Slack = Required\ Time - Arrival\ Time
\]
$$

$$
\[
Slack = 10.01 - 10.01
\]
$$

$$
\[
\boxed{Slack \approx 0.00\ ns}
\]
$$

The report shows approximately zero slack. This means the critical path is at the setup timing boundary, with practically no timing margin.

#### Comparison of Clock Periods

| Parameter | 10.50 ns | 10.64 ns |
|---|---:|---:|
| Data Arrival Time | 10.01 ns | 10.01 ns |
| Data Required Time | 9.87 ns | 10.01 ns |
| Worst Slack | -0.14 ns | -0.00 ns |
| Timing Result | Violated | Boundary |

**Observation:**

- At 10.50 ns, the design has a setup violation of 0.14 ns.
- At 10.64 ns, the reported slack is approximately zero.
- Increasing the clock period provides more time for the data to reach the endpoint.
- The critical path is therefore close to its timing limit around 10.64 ns.
  
### Final Observation

The minimum passing period in the tested sweep is 10.65 ns for the reported internal register-to-register setup path.

At smaller periods, the available setup time becomes insufficient, resulting in negative slack.

---

# 3. STEP 3 – MANUAL CRITICAL-PATH PREDICTION

## 3.1 Objective

Before examining the synthesized timing report, potential critical paths were predicted manually by inspecting the RVMYTH RTL in `rvmyth.tlv`.

The purpose is to understand which combinational logic structures may contribute to the longest register-to-register delay.

## 3.2 Predicted Critical Path 1 – Forwarding MUX and ALU

The forwarding logic selects between register-file data and a previously computed result.

```verilog
$src1_value[31:0] =
    ((>>1$rd == $rs1) && >>1$rf_wr_en)
    ? >>1$result : $rf_rd_data1[31:0];

$src2_value[31:0] =
    ((>>1$rd == $rs2) && >>1$rf_wr_en)
    ? >>1$result : $rf_rd_data2[31:0];
```

The selected operands are then processed by the ALU.

**Potential critical logic:**

- Register comparison.
- Forwarding condition generation.
- Multiplexer selection.
- ALU arithmetic or logical operation.

This path was considered a possible timing bottleneck because it combines selection logic with computation.

## 3.3 Predicted Critical Path 2 – Branch Comparator and PC Selection

The branch comparator determines whether a branch should be taken.

```verilog
$taken_br
```

The next PC is selected using branch, jump, and sequential execution conditions.

```verilog
$pc[31:0] = (>>1$reset) ? 32'd0 :
            (>>3$valid_taken_br) ? >>3$br_tgt_pc :
            (>>3$valid_load) ? >>3$inc_pc :
            (>>3$valid_jump && >>3$is_jal) ? >>3$br_tgt_pc :
            (>>3$valid_jump && >>3$is_jalr) ? >>3$jalr_tgt_pc :
            >>1$inc_pc;
```

**Potential critical logic:**

- Branch comparison.
- Branch control generation.
- Conditional selection.
- PC selection multiplexer.

Multiple conditional decisions can contribute to combinational delay.

## 3.4 Predicted Critical Path 3 – Register-File Read, Forwarding and JALR Target

The forwarded source operand is used to calculate the JALR target.

```verilog
$jalr_tgt_pc[31:0] = $src1_value + $imm;
```

**Potential critical logic:**

- Register-file read selection.
- Forwarding multiplexer.
- Immediate addition.
- Target address generation.

## 3.5 Predicted Critical Path 4 – ALU Result and Register-File Write Data

```verilog
$rf_wr_data[31:0] =
    !$valid ? >>2$ld_data[31:0] : $result[31:0];
```

**Potential critical logic:**

- Result selection.
- Load-data selection.
- Multiplexer delay.
- Register-file write-data preparation.

## 3.6 Manual Prediction Summary

| No. | Potential critical path | Main combinational logic |
|---:|---|---|
| 1 | Forwarding MUX → ALU | Comparison, MUX, ALU |
| 2 | Branch comparator → PC selection | Comparator, control logic, MUX |
| 3 | Register-file read → JALR target | Read selection, forwarding, adder |
| 4 | ALU result → RF write data | Result selection, MUX |

These are manually predicted candidate paths. They are not confirmed timing paths until the synthesized netlist is analyzed.

**Screenshot 8 – Handwritten Critical-Path Prediction**

<img width="1600" height="943" alt="WhatsApp Image 2026-12-07 at 09 00 45" src="https://github.com/user-attachments/assets/ee5b05b6-0d44-4371-a0de-f91056de10c0" />

---

## 3.7 Comparison Between Predicted and Actual STA Critical Path

The manually predicted critical paths were based on possible RTL-level bottlenecks in the RVMYTH processor, such as ALU operations, forwarding logic, branch decisions, and PC selection.

However, the initial STA report identified the actual worst register-to-register path in the synthesized gate-level netlist.

### Actual Critical Path Identified by STA

| Parameter | Actual STA Result |
|---|---|
| Startpoint | `_9532_` |
| Endpoint | `_10034_` |
| Intermediate cell 1 | `sky130_fd_sc_hd__clkinv_1` |
| Intermediate cell 2 | `sky130_fd_sc_hd__o211ai_1` |
| Data arrival time | 10.01 ns |
| Critical path type | Register-to-register setup path |

**Reported critical path:**

```text
_9532_/Q
    |
    v
_8103_/Y  (clkinv_1)
    |
    v
_8106_/Y  (o211ai_1)
    |
    v
_10034_/D
```

The critical path consists of the following stages:

1. Flip-flop `_9532_` launches the data from its Q output.
2. The signal propagates through inverter `_8103_`.
3. The inverted signal propagates through gate `_8106_`.
4. The resulting signal reaches the D input of flip-flop `_10034_`.

### 3.7.1 Critical Path Investigation – High-Fanout Net

During the review, Sir pointed out that the reported critical path contained only an inverter and an O211AI gate, but the total data arrival time was approximately 10 ns.

Two small logic gates alone would not normally explain such a large delay. Therefore, the path was investigated further using the additional electrical information available in OpenSTA.

The following command was used:

```tcl
report_checks -path_delay max -fields {slew cap fanout input_pins}
```

This provided additional information about:

- **Slew:** Signal transition time at the timing points.
- **Capacitance:** Load capacitance seen by the cells.
- **Fanout:** Number of loads driven by a net.
- **Input pins:** Pins through which the signal propagates.

### 3.7.2 Netlist Investigation of Inverter `_8103_`

The critical path contains inverter `_8103_`, whose connections were investigated in the synthesized netlist.

The inverter connections were identified as:

```verilog
sky130_fd_sc_hd__clkinv_1 _8103_ (
    .A(\core.CPU_reset_a4 ),
    .Y(_3850_)
);
```

This establishes that:

- Input of inverter `_8103_`: `CPU_reset_a4`
- Output of inverter `_8103_`: `_3850_`

The net `_3850_` was then investigated in the synthesized netlist.

The search identified **255 matching references** to `_3850_`:

- 1 driver connection from inverter `_8103_`
- 254 sink connections receiving the signal

Therefore, the inverter output net has approximately **254 loads** in the synthesized netlist.

### 3.7.3 Why Does the Inverter Contribute Such a Large Delay?

The inverter is not slow simply because it is an inverter. The important factor is the large load connected to its output.

Inverter `_8103_` drives net `_3850_`, which connects to a large number of sink pins.

A high fanout generally increases the total capacitive load seen by the driving cell.

The larger load makes it harder for the inverter to charge and discharge the connected capacitances quickly. This increases the output transition time (slew) and can increase the cell delay.

The timing report showed the following observations:

| Timing Point | Cell | Delay |
|---|---|---:|
| `_9532_/Q` | `dfxtp_1` | 4.40 ns |
| `_8103_/Y` | `clkinv_1` | 5.06 ns |
| `_8106_/Y` | `o211ai_1` | 0.54 ns |

The data arrival time can be understood as:

$$
\[
T_{arrival}=T_{clk-to-Q}+T_{inv}+T_{o211ai}
\]
$$

$$
\[
T_{arrival}=4.40+5.06+0.54
\]
$$

$$
\[
\boxed{T_{arrival}=10.00\ ns\approx10.01\ ns}
\]
$$

The inverter contributes approximately 5.06 ns, making it the largest individual combinational-cell delay in this reported path.

The high-fanout net `_3850_` is an important reason for investigating this inverter delay. Its large number of sink connections can create a significant capacitive load and slow down the signal transition.

**Important observation:** The critical path is not dominated by a complex ALU operation in this report. Instead, the reported path is strongly affected by the high-fanout reset-related logic associated with `CPU_reset_a4`.

The netlist search identified 254 sink connections. This is a connection count from the synthesized netlist, not a substitute for a physical post-route fanout or capacitance measurement.

### 3.7.4 Final Critical Path Interpretation

The investigation established that the critical path delay is influenced by three main components:

1. Clock-to-Q delay of the launching flip-flop `_9532_`.
2. Large delay through inverter `_8103_`, whose output drives the high-fanout net `_3850_`.
3. Delay through O211AI gate `_8106_` before reaching endpoint `_10034_`.

This investigation helped explain why a path containing only two intermediate logic cells can still have a large data arrival time.

The manually predicted RTL paths describe possible bottlenecks, whereas STA identifies the actual worst mapped path in the synthesized netlist. The netlist investigation further explains the electrical reason behind the observed delay.

---

# 4. STEP 4 – THINK AND ANSWER

## 4.1 Why Might the Author Have Chosen an 11 ns Clock Period?

The original SDC file specifies an 11 ns clock period.

The corresponding target frequency is:

$$
\[
f=\frac{1}{T}
\]
$$

$$
\[
f=\frac{1}{11\times10^{-9}}
\]
$$

$$
\[
\boxed{f\approx90.91\ MHz}
\]
$$

The custom STA analysis was performed with a more aggressive clock period to understand the timing limit of the synthesized design.

The observed results were:

| Clock Period | Worst Setup Slack | Timing Observation |
|---|---:|---|
| 10.50 ns | -0.14 ns | Setup violation |
| 10.64 ns | Approximately -0.00 ns | At the timing boundary |
| 10.65 ns | +0.01 ns | Slightly positive slack |
| 11.00 ns | +0.36 ns | Positive timing margin |

At 10.50 ns, the required data arrival time is smaller than the actual data arrival time, resulting in a negative slack.

At 10.65 ns, the reported worst setup slack is slightly positive, indicating that the analyzed internal path meets the constraint with very little margin.

At 11 ns, the design has a larger positive setup slack of approximately 0.36 ns.

Therefore, the author may have selected 11 ns because it is a convenient rounded clock period that provides additional setup timing margin compared with the minimum passing period observed in the custom STA sweep.

However, the exact reason for selecting 11 ns cannot be confirmed without the original design specification.

## 4.2 The Real Simulated Clock Is 35.4 ns, but STA Closes at 10.65 ns. How Much Margin Does the Design Really Have, and Why Might the Author Still Constrain at 11 ns?

This question highlights the difference between the actual clock generated by the behavioral PLL model and the clock period imposed by the STA constraint.

### 1. Actual Behavioral PLL Clock

From the testbench and behavioral PLL model, the theoretical internal clock period was derived as:

$$
\[
T_{CLK}=35.416\ ns
\]
$$

The corresponding frequency is:

$$
\[
f_{CLK}=\frac{1}{35.416\times10^{-9}}
\]
$$

$$
\[
\boxed{f_{CLK}\approx28.235\ MHz}
\]
$$

The GTKWave measurement gave a practical clock period of 36.396 ns.

Thus, the behavioral PLL operates at approximately 28 MHz based on the theoretical period.

### 2. STA Clock Constraint

For custom STA, a much smaller clock period of 10.65 ns was applied through the custom SDC file.

This corresponds to:

$$
\[
f_{STA}=\frac{1}{10.65\times10^{-9}}
\]
$$

$$
\[
\boxed{f_{STA}\approx93.90\ MHz}
\]
$$

The STA analysis therefore checks whether the synthesized design can satisfy a much faster clock target than the clock generated by the behavioral PLL model.

At 10.65 ns, the reported worst setup slack is approximately +0.01 ns.

### 3. Actual Period Difference

Comparing the theoretical behavioral PLL period with the custom STA constraint:

$$
\[
T_{margin}=T_{actual}-T_{STA}
\]
$$

$$
\[
T_{margin}=35.416-10.65
\]
$$

$$
\[
\boxed{T_{margin}=24.766\ ns}
\]
$$

This means the behavioral PLL period is approximately 24.77 ns longer than the aggressive STA target.

The comparison is:

| Parameter | Value |
|---|---:|
| Theoretical behavioral PLL period | 35.416 ns |
| Practical GTKWave period | 36.396 ns |
| Custom STA clock period | 10.65 ns |
| Difference between theoretical PLL period and STA target | 24.766 ns |
| Custom STA worst slack at 10.65 ns | +0.01 ns |

The 24.766 ns difference represents the additional clock-period budget available when comparing the behavioral PLL period with the 10.65 ns STA target. It should not be confused with the STA-reported setup slack.

### 4. Why Is the 11 ns Constraint Still Reasonable?

Although the behavioral PLL operates at approximately 35.4 ns, the original SDC specifies 11 ns.

There are several possible reasons:

1. **Higher-frequency timing target:** An 11 ns constraint checks the design against an approximately 90.91 MHz target, rather than limiting the analysis to the slower behavioral PLL frequency.

2. **Additional timing margin:** The custom STA result at 11 ns has approximately +0.36 ns setup slack, compared with only +0.01 ns at 10.65 ns.

3. **Rounded design target:** 11 ns is a convenient timing target that is slightly more relaxed than the observed 10.65 ns boundary.

4. **Design-level timing requirement:** The SDC may represent an intended timing requirement rather than the frequency of the behavioral PLL model used in simulation.

### 5. Final Interpretation

The behavioral PLL period and the STA clock period serve different purposes.

- The behavioral PLL period describes the clock generated by the simulation model.
- The STA clock period specifies the timing target against which the synthesized design is analyzed.
- The positive slack at 10.65 ns indicates that the analyzed internal path can satisfy a much faster clock target than the behavioral PLL currently generates.
- The 11 ns original constraint provides additional timing margin compared with the 10.65 ns custom constraint.

Therefore, the design has substantial period headroom relative to its simulated clock, while the STA analysis demonstrates that the critical path is close to its timing limit when checked against the much faster 10.65 ns target.

The actual operating frequency of a physical implementation would still depend on the real PLL configuration, implementation parasitics, and complete timing constraints.

---

# 5. CONCLUSION

In this task, the VSDBabySoC design was analyzed through pre-synthesis simulation, clock-period derivation, synthesis, custom timing constraint development, and Static Timing Analysis using OpenSTA.

Initially, the behavioral PLL clock period was derived from the testbench and PLL model. The theoretical period was approximately 35.416 ns, while the practical GTKWave measurement was 36.396 ns.

The original SDC file specified an 11 ns clock period. A custom SDC file was then created with a 10.65 ns clock period, an assumed clock uncertainty of 0.5 ns, and assumed input and output delays equal to 10% of the clock period.

The synthesized SKY130 gate-level netlist was analyzed using OpenSTA. The initial STA report identified the critical register-to-register path from flip-flop `_9532_` to flip-flop `_10034_`, with a data arrival time of approximately 10.01 ns.

During the critical path investigation, additional timing information such as slew, capacitance, and fanout was examined. The investigation revealed that inverter `_8103_` drives net `_3850_`, which has 254 sink connections in the synthesized netlist.

This high fanout helps explain why the inverter contributes approximately 5.06 ns of delay, despite being a simple logic cell. The critical path is therefore influenced not only by the number of logic stages but also by the electrical loading of the nets.

A clock-period sweep was performed to understand the timing boundary:

- At 10.50 ns, the design showed a setup violation of -0.14 ns.
- At 10.64 ns, the reported slack was approximately zero.
- At 10.65 ns, the reported slack was slightly positive at +0.01 ns.
- At 11 ns, the reported slack was approximately +0.36 ns.

Thus, 10.65 ns was identified as the minimum passing period in the tested sweep for the analyzed internal register-to-register path. A slightly larger clock period provides additional timing margin.

The task also demonstrated the difference between the simulated behavioral PLL clock and the clock period used for STA. Although the behavioral PLL period is approximately 35.4 ns, the synthesized design was analyzed against a much more aggressive 10.65 ns timing target.

Overall, this task demonstrated that timing analysis requires more than identifying logic gates in a critical path. Cell delay, clock-to-Q delay, slew, capacitance, and fanout all contribute to the total path delay. Investigating the synthesized netlist and electrical characteristics helped explain the actual critical path and its timing behavior.

---

# 6. LEARNING OUTCOMES

Through this task, I learned:

1. **Clock derivation:** How to calculate the theoretical clock period from a testbench and behavioral PLL model and verify it using GTKWave.

2. **Clock constraint understanding:** How to interpret an SDC clock definition and distinguish the simulated clock period from the STA timing target.

3. **Custom SDC development:** How to define clock uncertainty, input delays, and output delays using timing constraints.

4. **RTL synthesis:** How to synthesize the VSDBabySoC RTL into a SKY130 technology-mapped gate-level netlist using Yosys.

5. **OpenSTA analysis:** How to read timing reports and understand startpoints, endpoints, data arrival time, data required time, and setup slack.

6. **Critical path identification:** How to identify the actual worst register-to-register path from the synthesized netlist instead of relying only on RTL-level predictions.

7. **High-fanout investigation:** How to trace a critical-path net through the synthesized netlist and identify the 254 sink connections driven by inverter `_8103_`.

8. **Electrical timing parameters:** How slew, capacitance, and fanout influence cell delay and signal transition behavior.

9. **Clock-period sweep:** How to vary the clock period and observe setup slack to identify the timing boundary of the analyzed path.

10. **Timing margin analysis:** How to distinguish the actual behavioral PLL period from the more aggressive clock constraint used during STA.

11. **Timing closure understanding:** Why a path with only a few logic cells can become critical due to high capacitive loading and why timing optimization must consider both logic depth and electrical characteristics.

---

# 7. FINAL RESULT

| Item | Result |
|---|---|
| Theoretical behavioral PLL clock period | 35.416 ns |
| Practical GTKWave clock period | 36.396 ns |
| Original SDC clock period | 11 ns |
| Original SDC WNS | +0.86 ns |
| Custom SDC clock uncertainty | 0.5 ns (assumed) |
| Assumed I/O delay | 10% of clock period |
| Custom STA WNS at 11 ns | +0.36 ns |
| Custom STA WNS at 10.65 ns | +0.01 ns |
| WNS at 10.64 ns | Approximately -0.00 ns |
| WNS at 10.50 ns | -0.14 ns |
| Critical path startpoint | `_9532_` |
| Critical path endpoint | `_10034_` |
| High-fanout inverter | `_8103_` (`clkinv_1`) |
| High-fanout output net | `_3850_` |
| Identified sink connections | 254 |
| Inverter delay | 5.06 ns |
| Data arrival time | 10.01 ns |
| Minimum passing period in tested sweep | **10.65 ns** |
| Corresponding STA target frequency | **Approximately 93.90 MHz** |
| DAC output timing | Not verified – no suitable timing path found |

**Final Note:** The minimum passing period refers to the analyzed internal register-to-register path under the applied custom STA constraints. The high-fanout investigation was based on the synthesized netlist connection count. The physical implementation may have different loading and delay after placement and routing. The clock uncertainty and I/O delay values used in this exercise are assumptions and should be replaced with actual design specifications when available.
