# TASK : Constraint Derivation and Static Timing Analysis (STA)

## 1. Objective

The objective of this task is to understand and perform Static Timing Analysis (STA) on the VSDBabySoC design.

The work includes:

* Performing pre-synthesis simulation and analyzing clock waveforms.
* Deriving the clock period from the Verilog testbench and PLL behavioral model.
* Understanding the original SDC timing constraints.
* Predicting potential critical paths from the RTL design.
* Running synthesis and generating a gate-level netlist.
* Performing initial STA using OpenSTA.
* Analyzing setup timing and slack.

**Design:** VSDBabySoC
**Technology:** SkyWater SKY130
**Timing library:** `sky130_fd_sc_hd__tt_025C_1v80.lib`
**STA tool:** OpenSTA 2.3.0

---

## 2. Step 1 – Pre-Synthesis Simulation

### Objective

To simulate the RTL design before synthesis and observe the clock signals and design behavior using GTKWave.

### Commands Used

Navigate to the project directory:

```bash
cd ~/soc_task/VSDBabySoC
```
Run the pre-synthesis simulation:

```bash
make pre_synth_sim
```

Check the generated files:

```bash
ls output/pre_synth_sim/
```

Open the generated waveform:

```bash
gtkwave output/pre_synth_sim/pre_synth_sim.vcd
```

### Observations

* The pre-synthesis simulation generated a VCD waveform.
* The waveform was opened and inspected using GTKWave.
* The clock signals were observed to understand their timing behavior.

### Screenshot 1 – Pre-Synthesis Waveform
<img width="1607" height="720" alt="waveform" src="https://github.com/user-attachments/assets/aab69045-ce15-4d33-a342-445a803261cc" />


---

## 3. Step 2 – Clock Period Derivation

The clock period was derived by inspecting the Verilog testbench and the behavioral PLL model.

### 3.1 Testbench Clock Generation

The testbench contains the following code:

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

### 3.2 Reference Clock Calculation

The REF signal toggles after every 100 ns.

Therefore:

$$
T_{REF}=2\times100=200\ ns
$$

$$
f_{REF}=\frac{1}{200\ ns}=5\ MHz
$$

### 3.3 VCO_IN Calculation

The VCO_IN signal toggles after every 41.665 ns.

Therefore:

$$
T_{VCO\_IN}=2\times41.665
$$

$$
T_{VCO\_IN}=83.33\ ns
$$

$$
f_{VCO\_IN}\approx12\ MHz
$$

### 3.4 PLL Output Clock Calculation

The behavioral PLL model initializes its period as:

```verilog
period = 25.0;
```
Since the reference clock period is 200 ns:

$$
T_{CLK}=\frac{200}{8}=25\ ns
$$

Therefore:

$$
f_{CLK}=\frac{1}{25\ ns}=40\ MHz
$$
### Clock Calculations
<img width="1600" height="1072" alt="WhatsApp Image 2026-12-07 at 09 07 29" src="https://github.com/user-attachments/assets/121c30c9-ee47-4943-b5a1-df0cd14fd657" />

### Clock Summary

| Signal              |   Period |               Frequency |
| ------------------- | -------: | ----------------------: |
| REF                 |   200 ns |                   5 MHz |
| VCO_IN              | 83.33 ns |    Approximately 12 MHz |
| PLL CLK             |    25 ns |                  40 MHz |
| Original STA target |    11 ns | Approximately 90.91 MHz |

**Important observation:** The actual behavioral PLL output period is 25 ns, whereas the original SDC specifies an 11 ns timing target. These are different values: the SDC constraint does not change the simulation clock.

---

## 4. Step 3 – Manual Critical-Path Prediction

Before analyzing the synthesized netlist, potential critical paths were identified by inspecting the RISC-V processor RTL (`rvmyth.tlv`).

The following paths were identified as candidates for timing-critical combinational logic.

### 4.1 Forwarding MUX and ALU

The forwarding logic selects between register-file data and forwarded results.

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

* Register comparison.
* Forwarding selection.
* Multiplexer delay.
* ALU arithmetic or logical operation.

### 4.2 Branch Comparator and PC Selection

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

* Branch comparison.
* Branch control generation.
* Multiple conditional selections.
* PC selection multiplexer.

### 4.3 Register-File Read, Forwarding and JALR Target

The forwarded source operand is used in calculating the JALR target.

```verilog
$jalr_tgt_pc[31:0] = $src1_value + $imm;
```

**Potential critical logic:**

* Register-file read selection.
* Forwarding multiplexer.
* Immediate addition.

### 4.4 ALU Result and Register-File Write Data

```verilog
$rf_wr_data[31:0] =
    !$valid ? >>2$ld_data[31:0] : $result[31:0];
```

**Potential critical logic:**

| No. | Potential critical path          | Main combinational logic          |
| --- | -------------------------------- | --------------------------------- |
| 1   | Forwarding MUX → ALU             | Comparison, MUX, ALU              |
| 2   | Branch comparator → PC selection | Comparator, control logic, MUX    |
| 3   | Register-file read → JALR target | Read selection, forwarding, adder |
| 4   | ALU result → RF write data       | Result selection, MUX             |

These are manually predicted candidate paths. 

### Screenshot 2 – Manual Critical-Path Analysis
<img width="1600" height="943" alt="WhatsApp Image 2026-12-07 at 09 00 45" src="https://github.com/user-attachments/assets/9c9a956f-f971-432a-9bea-dbb67489bee3" />

---

## 5. Step 4 – Synthesis

### Objective

To convert the RTL design into a technology-mapped gate-level netlist using Yosys and the SKY130 standard-cell library.

### Command

```bash
make synth
```

The Makefile invokes Yosys through the OpenLane Docker image:

### Generated Files

The synthesis process generated:

```text
output/
├── synth/
│   ├── vsdbabysoc.synth.v
│   └── synth.log
```

* `vsdbabysoc.synth.v`: Technology-mapped gate-level netlist.
* `synth.log`: Synthesis log containing cell statistics and synthesis information.

The synthesized netlist uses SKY130 standard cells, including flip-flops, inverters, NAND gates, NOR gates, XOR gates, and multiplexing logic.

---

## 6. Step 5 – Understanding the Original SDC

The original synthesis SDC is:

**File:** `src/sdc/vsdbabysoc_synthesis.sdc`

```tcl
set_units -time ns
create_clock [get_pins {pll/CLK}] -name clk -period 11
```

### Explanation

| SDC command          | Purpose                           |
| -------------------- | --------------------------------- |
| `set_units -time ns` | Sets timing units to nanoseconds. |
| `get_pins {pll/CLK}` | Selects the PLL clock output pin. |
| `create_clock`       | Defines the clock for STA.        |
| `-name clk`          | Assigns the clock name.           |
| `-period 11`         | Specifies an 11 ns timing target. |

The constrained clock frequency is:

$$
f=\frac{1}{11\ ns}
$$

$$
f\approx90.91\ MHz
$$

The 11 ns value is an STA constraint, not the behavioral PLL clock period.

---

## 7. Step 6 – Initial Static Timing Analysis

### Objective

To analyze the synthesized gate-level netlist using OpenSTA and identify setup timing behavior under the original 11 ns SDC constraint.

### STA Configuration

**File:** `src/script/sta.conf`

### Command to Run STA

From the project root:

```bash
make sta
```

The Makefile invokes OpenSTA inside the OpenLane Docker environment:

The output is saved to:

```text
output/sta/sta.log
```

### Initial STA Result

The initial OpenSTA execution successfully loaded the timing libraries, linked the synthesized netlist, and reported a setup timing path.

| Parameter            | Reported result |
| -------------------- | --------------: |
| Clock period         |           11 ns |
| Startpoint           |        `_9532_` |
| Endpoint             |       `_10034_` |
| Path group           |           `clk` |
| Path type            |           `max` |
| Data arrival time    |        10.01 ns |
| Data required time   |        10.87 ns |
| Reported setup slack |        +0.86 ns |

<img width="1063" height="800" alt="sta first" src="https://github.com/user-attachments/assets/2bd1552f-5792-4764-9616-2797b2c42a11" />


### Reported Critical Path

```text
9532_/Q
   |
   v
8103_/Y  (sky130_fd_sc_hd__clkinv_1)
   |
   v
8106_/Y  (sky130_fd_sc_hd__o211ai_1)
   |
   v
10034_/D
```

### Timing Calculation

The reported slack is:

$$
Slack = Required\ Time - Arrival\ Time
$$

$$
Slack = 10.87 - 10.01
$$

$$
\boxed{Slack=+0.86\ ns}
$$

Positive slack indicates that the reported path meets the setup timing requirement at the 11 ns constraint.


## 10. Conclusion

The VSDBabySoC RTL design was simulated before synthesis, and the clock behavior was analyzed using the testbench and behavioral PLL model.

The synthesized design was mapped to SKY130 standard cells and analyzed using OpenSTA with the original 11 ns clock constraint.

The initial STA report showed a setup slack of +0.86 ns for the reported register-to-register path, indicating that this particular path meets the setup timing requirement.

Further analysis is required to verify overall design timing closure, derive justified timing constraints, and determine the minimum clock period that satisfies the setup timing requirement.

**Current status:** Initial STA completed. Custom constraint derivation and minimum-period analysis are in progress.
