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

## 1.4 Testbench Stimulus

The testbench generates the reference and VCO-related input signals.

```verilog
`timescale 1ns / 1ps

initial begin
    repeat(600) begin
        ENb_VCO = 1;
        #100 REF = ~REF;
        #(83.33/2) VCO_IN = ~VCO_IN;
    end
    $finish;
end
```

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
3. Create a custom SDC with clock uncertainty and I/O delays.
4. Run OpenSTA on the synthesized netlist.
5. Sweep different clock periods and determine the minimum period for which WNS is non-negative.

## 2.2 Deriving the Actual Clock Period

### A. Reference Clock – REF

From the testbench:

```verilog
#100 REF = ~REF;
```

The REF signal toggles every 100 ns.

Therefore:

\[
T_{REF}=2\times100=200\ ns
\]

\[
f_{REF}=\frac{1}{200\ ns}=5\ MHz
\]

### B. VCO Input – VCO_IN

From the testbench:

```verilog
#(83.33/2) VCO_IN = ~VCO_IN;
```

The VCO_IN signal toggles every 41.665 ns.

Therefore:

\[
T_{VCO\_IN}=2\times41.665
\]

\[
T_{VCO\_IN}=83.33\ ns
\]

\[
f_{VCO\_IN}\approx12\ MHz
\]

### C. PLL Output Clock – CLK

The behavioral PLL model contains:

```verilog
real period, lastedge, refpd;

initial begin
    lastedge = 0.0;
    period = 25.0;
    CLK <= 0;
end

always @(posedge REF) begin
    if (lastedge > 0.0) begin
        refpd = $realtime - lastedge;
        period = (refpd / 8.0);
    end
    lastedge = $realtime;
end
```

The PLL divides the measured reference period by 8.

\[
T_{CLK}=\frac{T_{REF}}{8}
\]

\[
T_{CLK}=\frac{200}{8}=25\ ns
\]

\[
f_{CLK}=\frac{1}{25\ ns}=40\ MHz
\]

**Important observation:** The behavioral PLL produces a 25 ns clock. The original SDC's 11 ns value is a timing-analysis target; it does not change the simulated clock.

### Clock Summary

| Signal | Period | Frequency |
|---|---:|---:|
| REF | 200 ns | 5 MHz |
| VCO_IN | 83.33 ns | Approximately 12 MHz |
| PLL CLK | 25 ns | 40 MHz |
| Original STA target | 11 ns | Approximately 90.91 MHz |

**Screenshot 2 – Handwritten Clock Calculations**

<img width="1600" height="1072" alt="WhatsApp Image 2026-12-07 at 09 07 29" src="https://github.com/user-attachments/assets/bc3b381a-04e7-494c-b9c3-80046609f72e" />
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

\[
f=\frac{1}{11\ ns}
\]

\[
f\approx90.91\ MHz
\]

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

The main STA configuration is:

**File:** `src/script/sta.conf`

```tcl
read_liberty -min ./lib/sky130_fd_sc_hd__tt_025C_1v80.lib
read_liberty -max ./lib/sky130_fd_sc_hd__tt_025C_1v80.lib

read_liberty -min ./lib/avsdpll.lib
read_liberty -max ./lib/avsdpll.lib

read_liberty -min ./lib/avsddac.lib
read_liberty -max ./lib/avsddac.lib

read_verilog ../output/synth/vsdbabysoc.synth.v

link_design vsdbabysoc

read_sdc ./sdc/vsdbabysoc_synthesis.sdc

report_check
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

\[
Slack=Required\ Time-Arrival\ Time
\]

\[
Slack=10.87-10.01
\]

\[
\boxed{Slack=+0.86\ ns}
\]

A positive slack indicates that the reported setup path meets the 11 ns timing constraint.

---

## 2.6 Creating a Custom SDC

A separate SDC file was created to avoid modifying the original constraint file.

**File:** `src/sdc/vsdbabysoc_task17.sdc`

The custom SDC includes:

- Clock period.
- Clock uncertainty.
- Assumed input delay.
- Assumed output delay.

### Custom SDC Used for the 10.65 ns Result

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

### Justification of the Constraints

**1. Clock period**

The clock period is varied during the STA sweep to determine the minimum passing period.

**2. Clock uncertainty**

```tcl
set_clock_uncertainty 0.5 [get_clocks clk]
```

A 0.5 ns uncertainty was assumed as a timing margin to account for possible clock variation and uncertainty.

This is an engineering assumption for the exercise. The actual uncertainty should ideally be obtained from the PLL jitter and clock specifications.

**3. Input delay**

```tcl
set_input_delay $input_delay_value \
    -clock [get_clocks clk] [get_ports reset]
```

The reset input is treated as a digital control input for this simplified timing exercise.

**4. Output delay**

```tcl
set_output_delay $output_delay_value \
    -clock [get_clocks clk] [get_ports OUT]
```

An assumed output timing budget is applied to the DAC output port.

The output is analog, so this constraint is only a formal timing assumption, not a complete analog interface timing specification.

**5. I/O delay calculation**

The assumed I/O delay percentage is:

\[
IO\_PCT=10\%
\]

At a clock period of 10.65 ns:

\[
T_{IO}=0.10\times10.65
\]

\[
\boxed{T_{IO}=1.065\ ns}
\]

---

## 2.7 Custom STA Configuration

A separate STA configuration was created:

**File:** `src/script/sta_task17.conf`

It uses the custom SDC:

```tcl
read_sdc ./sdc/vsdbabysoc_task17.sdc
```

The following reporting commands were added:

```tcl
report_checks -path_delay max

report_worst_slack -max

report_checks -from [get_ports reset] -path_delay max

report_checks -to [get_ports OUT] -path_delay max
```

These commands report:

- Worst maximum-delay path.
- Worst setup slack.
- Reset input timing path.
- Output timing path, if a valid path exists.

---

## 2.8 Custom STA Result at 10.65 ns

With the custom SDC applied, the following results were obtained.

### Register-to-Register Critical Path

| Parameter | Result |
|---|---:|
| Clock period | 10.65 ns |
| Clock uncertainty | 0.50 ns |
| Data arrival time | 10.01 ns |
| Data required time | 10.02 ns |
| WNS | **+0.01 ns** |

The internal register-to-register path meets the setup requirement with a very small positive margin.

### Reset Input Timing Path

| Parameter | Result |
|---|---:|
| Input delay | 1.065 ns |
| Data arrival time | 1.07 ns |
| Data required time | 10.05 ns |
| Slack | **+8.98 ns** |

The reset input timing path also meets the timing requirement.

### Screenshot 4 – Custom SDC and STA Result at 10.65 ns

<img width="1041" height="716" alt="oqn sdc" src="https://github.com/user-attachments/assets/c1b682d6-50b1-4fae-b5c4-cc8286573bd2" />
<img width="717" height="710" alt="10 65" src="https://github.com/user-attachments/assets/f0a74576-2424-4de6-9e5e-52d2b979c560" />
<img width="831" height="722" alt="image" src="https://github.com/user-attachments/assets/cfbe3d48-4370-4557-b046-18776f7b7b3a" />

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

\[
\boxed{T_{min}=10.65\ ns}
\]

The corresponding maximum frequency is:

\[
f_{max}=\frac{1}{10.65\ ns}
\]

\[
\boxed{f_{max}\approx93.90\ MHz}
\]

**Screenshot 5 – Clock Period Sweep**

<img width="1600" height="1546" alt="image" src="https://github.com/user-attachments/assets/5869ebbb-12d4-4db0-bd2c-1dab0abca926" />


**Screenshot 6 – STA Result at 10.5 ns**

<img width="726" height="717" alt="10 5 clk" src="https://github.com/user-attachments/assets/28fd0876-d974-441f-bc88-5de985aae606" />


**Screenshot 7 – STA Result at 10.64 ns**

<img width="712" height="712" alt="10 64" src="https://github.com/user-attachments/assets/837cc60d-bbbf-463a-8880-743f890701fa" />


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

## 3.7 Comparison Between Prediction and Actual STA

The initial STA report identified:

| Parameter | Actual STA result |
|---|---|
| Startpoint | `_9532_` |
| Endpoint | `_10034_` |
| Intermediate cell 1 | `sky130_fd_sc_hd__clkinv_1` |
| Intermediate cell 2 | `sky130_fd_sc_hd__o211ai_1` |
| Data arrival time | 10.01 ns |

Reported path:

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

The manually predicted paths describe possible RTL-level bottlenecks. The STA report identifies the actual worst mapped path in the synthesized netlist.

The internal cell names alone do not establish the exact RTL operation represented by the path. A detailed netlist cone trace would be required to map the reported startpoint and endpoint back to a specific RTL expression.

---

# 4. STEP 4 – THINK AND ANSWER

## 4.1 Why Might the Author Have Chosen an 11 ns Clock Period?

The original SDC specifies an 11 ns clock period, corresponding to a target frequency of approximately 90.91 MHz.

From the timing sweep:

- At 10.5 ns, WNS is negative.
- At 10.65 ns, WNS is slightly positive.
- At 11 ns, the design has a larger positive timing margin.

An 11 ns period may therefore have been selected as a convenient, rounded timing target that provides additional margin over the minimum passing period observed in this analysis.

The 10.65 ns value is a measured boundary from the tested sweep, whereas 11 ns is a simpler design constraint with more margin.

However, the exact reason the original author selected 11 ns cannot be established without the original design specification.

## 4.2 What Sets the Critical Path in the RVMYTH Pipeline?

The critical path is determined by the longest combinational delay between sequential elements in a clocked design.

In a processor pipeline, the delay can be affected by:

1. Register-file read and operand selection.
2. Forwarding logic and multiplexers.
3. ALU arithmetic and logical operations.
4. Branch comparison and control generation.
5. PC selection and target-address calculation.
6. Logic depth, cell delays, fanout, and interconnect loading.

The path with the largest setup delay determines the maximum achievable clock frequency for the analyzed timing constraints.

The actual critical path must be identified from the synthesized netlist using STA rather than inferred only from RTL.

---

# 5. CONCLUSION AND LEARNING OUTCOMES

## 5.1 Conclusion

The VSDBabySoC design was simulated before synthesis, and its clock behavior was derived from the testbench and behavioral PLL model. The internal PLL clock period was found to be 25 ns, while the original SDC specified an 11 ns timing target.

The synthesized SKY130 netlist was analyzed using OpenSTA. A custom SDC was developed with an assumed 0.5 ns clock uncertainty and 10% I/O timing budgets. The reported internal register-to-register path achieved +0.01 ns WNS at 10.65 ns, while the tested 10.5 ns case showed negative slack. Thus, 10.65 ns was identified as the minimum passing period in the tested sweep for the reported internal path.

The manually predicted RTL bottlenecks were compared with the actual mapped critical path. The exercise demonstrated the importance of validating RTL-based timing predictions using gate-level STA.

## 5.2 Learning Outcomes

Through this task, I learned:

- How to derive clock periods from a Verilog testbench and behavioral PLL model.
- How to interpret an SDC clock constraint and distinguish it from the simulated clock period.
- How to create custom SDC constraints with clock uncertainty and I/O delays.
- How to synthesize RTL into a SKY130 technology-mapped gate-level netlist.
- How to use OpenSTA to analyze setup paths, arrival time, required time, and slack.
- How to perform a clock-period sweep to identify a minimum passing period.
- How to compare manually predicted RTL critical paths with actual mapped timing paths.
- Why accurate I/O and clock specifications are important for reliable timing closure.

---

# 7. FINAL RESULT

| Item | Result |
|---|---|
| Actual behavioral PLL clock period | 25 ns |
| Original SDC target | 11 ns |
| Original SDC WNS | +0.86 ns |
| Custom SDC clock uncertainty | 0.5 ns (assumed) |
| Assumed I/O delay | 10% of clock period |
| Custom SDC WNS at 11 ns | +0.36 ns |
| Custom SDC WNS at 10.65 ns | +0.01 ns |
| Reset input path slack at 10.65 ns | +8.98 ns |
| WNS at 10.5 ns | -0.14 ns |
| Minimum passing period in tested sweep | **10.65 ns** |
| Corresponding frequency | **Approximately 93.90 MHz** |
| DAC output timing | Not verified – no timing path found |

**Final note:** The minimum-period result refers to the analyzed internal register-to-register path. The DAC output timing remains unverified because the available DAC Liberty model does not contain a suitable timing arc. The 0.5 ns uncertainty and 10% I/O budget are assumptions used for this exercise and should be replaced with actual interface and PLL specifications when available.
