# Configurable Traffic Light Controller IP

A beginner-friendly Verilog RTL project that models a small traffic light
controller IP for a two-way intersection. The design uses a Moore FSM with
parameterized timing, pedestrian request handling, emergency override, all-red
clearance, and a self-checking testbench.

## Features

- Synthesizable Verilog FSM
- Parameterized green, yellow, all-red, and pedestrian timing
- North-South / East-West traffic light outputs
- Pedestrian request input with `ped_walk` output
- Emergency mode that forces both directions red
- `enable` input to hold the current state
- Self-checking testbench with safety checks
- VCD waveform generation for GTKWave

## Block Diagram

```text
                  +-----------------------------+
clk ------------> |                             | ---> ns_light[1:0]
rst_n ----------> |  Traffic Light Controller   | ---> ew_light[1:0]
enable ---------> |                             | ---> ped_walk
ped_request ----> |  FSM + counter + request    |
emergency_mode -> |  latch                      |
                  +-----------------------------+
```

## Inputs and Outputs

| Signal | Direction | Description |
| --- | --- | --- |
| `clk` | input | Clock |
| `rst_n` | input | Active-low synchronous reset |
| `enable` | input | Holds the current state when low |
| `ped_request` | input | Requests a pedestrian crossing |
| `emergency_mode` | input | Forces both traffic directions red |
| `ns_light[1:0]` | output | North-South light: `00` red, `01` yellow, `10` green |
| `ew_light[1:0]` | output | East-West light: `00` red, `01` yellow, `10` green |
| `ped_walk` | output | High during pedestrian crossing |

## FSM State Table

| State | NS Light | EW Light | Ped Walk | Next State |
| --- | --- | --- | --- | --- |
| `S_NS_GREEN` | Green | Red | 0 | `S_NS_YELLOW` after `GREEN_TIME` cycles |
| `S_NS_YELLOW` | Yellow | Red | 0 | `S_ALL_RED` after `YELLOW_TIME` cycles |
| `S_ALL_RED` | Red | Red | 0 | `S_PED_CROSS` if a pedestrian request is pending, otherwise next green direction |
| `S_PED_CROSS` | Red | Red | 1 | Next green direction after `PED_TIME` cycles |
| `S_EW_GREEN` | Red | Green | 0 | `S_EW_YELLOW` after `GREEN_TIME` cycles |
| `S_EW_YELLOW` | Red | Yellow | 0 | `S_ALL_RED` after `YELLOW_TIME` cycles |
| `S_EMERGENCY` | Red | Red | 0 | Held while `emergency_mode` is high |

Normal direction sequence:

```text
NS_GREEN -> NS_YELLOW -> ALL_RED -> EW_GREEN -> EW_YELLOW -> ALL_RED -> repeat
```

If `ped_request` is seen, the controller inserts `S_PED_CROSS` during the next
all-red interval.

## RTL Structure

The design is split into the standard three-block FSM style:

- combinational **next-state logic**
- sequential **state register** (updates on `posedge clk`)
- combinational **output logic** (Moore: outputs depend only on current state)

The main RTL file is `traffic_light_fsm.v`.

## Verification

The testbench in `tb_traffic_light.v` performs directed checks for:

- normal light cycling
- pedestrian request handling
- emergency override
- `enable=0` hold behavior
- safety rule: NS and EW are never green at the same time
- safety rule: `ped_walk` is only active when both traffic lights are red

## Files

- `traffic_light_fsm.v` — the RTL module
- `tb_traffic_light.v` — self-checking testbench
- `scripts/run_sim.sh` — simple simulation script

## Running the simulation

Requires [Icarus Verilog](http://iverilog.icarus.com/) (`iverilog`, `vvp`) and
optionally [GTKWave](http://gtkwave.sourceforge.net/) to view waveforms.

```bash
sh scripts/run_sim.sh
```

Or run the commands manually:

```bash
iverilog -g2012 -o sim.out traffic_light_fsm.v tb_traffic_light.v
vvp sim.out
```

To inspect the waveform:

```bash
gtkwave traffic_light.vcd
```

You can also paste both files directly into
[EDA Playground](https://www.edaplayground.com/) (no local install needed) —
set the testbench as top module and simulate with Icarus Verilog.

## Sample output

```
time    NS              EW              PED
----    --              --              ---
86000   YELLOW          RED             0
116000  RED             RED             0
136000  RED             GREEN           0
...
PASS: all directed checks passed.
```

## Resume Keywords This Project Practices

- Verilog RTL design
- Moore finite state machine
- parameterized timing
- self-checking testbench
- waveform-based debug
- safety-property checking
- basic verification planning
- simulation automation

## Possible Next Steps

After this version is understood well, good beginner-friendly upgrades are:

- convert the testbench to SystemVerilog
- add simple SystemVerilog assertions
- add a basic APB-Lite register wrapper
- run lint with Verilator
- run basic synthesis with Yosys
