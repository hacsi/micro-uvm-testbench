# Micro-UVM Testbench

A small but complete UVM-style testbench for an 8-register file, written in SystemVerilog. It is built from the standard UVM base classes (`uvm_driver`, `uvm_monitor`, `uvm_scoreboard`, `uvm_env`) and includes a driver, a monitor, a self-checking scoreboard, an environment, and functional coverage.

The goal is to show how the main pieces of a UVM testbench fit together without the full complexity of sequences, phasing, and TLM connections.

## Architecture

```
                MICRO_UVM_TB (module)
   ┌───────────────────────────────────────────┐
   │  ENV (uvm_env)                            │
   │   ┌─────────┐   ┌─────────┐   ┌─────────┐ │
   │   │  DRV    │   │  MON    │   │  SCB    │ │
   │   │ writes  │   │ reads   │   │ compares│ │
   │   │ random  │   │ shuffled│   │ packets │ │
   │   │ data    │   │ + CVG   │   │ and MAX │ │
   │   └────┬────┘   └────┬────┘   └─────────┘ │
   └────────┼─────────────┼────────────────────┘
            │  virtual interface (VIF)
         ┌──┴─────────────┴──┐
         │  BUS_IF  (CABLE)  │
         └─────────┬─────────┘
                   │
              ┌────┴─────┐
              │ REG_FILE │  (DUT, 8 x 8-bit registers)
              └──────────┘
```

| Component | Class | Role |
|-----------|-------|------|
| Driver | `DRIVER` (extends `uvm_driver`) | Randomizes a data byte and writes it to registers 0 through 7. Captures the written bytes in `WPKT`. |
| Monitor | `MONITOR` (extends `uvm_monitor`) | Reads all 8 registers back in shuffled order, tracks the largest byte (`MAX`), and stores the data in address order in `RPKT`. Contains the coverage group `CVG`. |
| Scoreboard | `SCOREBOARD` (extends `uvm_scoreboard`) | Compares `WPKT` against `RPKT`, and independently confirms the maximum using the array `.max()` method. |
| Environment | `ENVIRON` (extends `uvm_env`) | Constructs the driver, monitor, and scoreboard, and prints the component topology. |

The driver and monitor reach the DUT through a virtual interface (`VIF_t`) pointing at the `BUS_IF` instance `CABLE`. The testbench copies the driver and monitor packets into the scoreboard, then calls the check methods.

## Files

| File | Description |
|------|-------------|
| `BUS_IF.sv` | Interface bundling the clock, write/read address, data, and write-enable signals |
| `REG_FILE.sv` | Design under test: 8 x 8-bit register file |
| `CLASS_PKG.sv` | Package holding the `DRIVER`, `MONITOR`, `SCOREBOARD`, and `ENVIRON` classes (imports `uvm_pkg`) |
| `MICRO_UVM_TB.sv` | Top-level testbench: clock, DUT, interface, environment, test sequence, and print blocks |

## Test flow

1. The testbench builds the environment at time 0.
2. It enables writing, and the driver writes a random byte to each of the 8 registers (8 clock cycles).
3. It disables writing, and the monitor reads every register back in a random order (8 clock cycles).
4. The testbench copies the packets into the scoreboard, which checks them.
5. The final block prints the largest byte and the coverage result.

## Functional coverage

The monitor has an embedded covergroup, `CVG`, with one coverpoint on the read address (`RADD`) that samples only while writing is disabled. A run that reads all 8 addresses reports 100% coverage. If any address is skipped, the percentage drops (for example, skipping one address gives 87.50%).

## Requirements

- A SystemVerilog simulator with UVM support. This project was developed with **Vivado Simulator (xsim) 2020.1** on Ubuntu, using the UVM library bundled with Vivado.

## How to run (Vivado xsim)

```bash
# Compile (interface and DUT first, then the class package, then the testbench)
xvlog --sv -L uvm BUS_IF.sv REG_FILE.sv CLASS_PKG.sv MICRO_UVM_TB.sv

# Elaborate
xelab -L uvm -timescale 1ns/1ns MICRO_UVM_TB -s sim_top

# Simulate
xsim sim_top -R
```

Add `+UVM_NO_RELNOTES` to the `xsim` command if you want to hide the UVM release-notes banner.

## Example output

Data values differ from run to run because the data is randomized.

```
------------------------------------------------------
Name               Type                    Size  Value
------------------------------------------------------
ENV                uvm_env                 -     @334
  DRV              uvm_driver #(REQ,RSP)   -     @343
    rsp_port       uvm_analysis_port       -     @362
    seq_item_port  uvm_seq_item_pull_port  -     @352
  MON              uvm_monitor             -     @372
  SCB              uvm_scoreboard          -     @381
------------------------------------------------------

  Write/read random data:
  -----------------------
   10 ns: REGS[0] <-- 8'h76
   ...
   80 ns: REGS[7] <-- 8'h78

   90 ns: REGS[3] --> 8'h39
   ...
  160 ns: REGS[1] --> 8'h16

Both packets match:
WPKT: '{118,22,217,57,1,216,2,120}
RPKT: '{118,22,217,57,1,216,2,120}

Confirming maximum:
   RPKT maximum value: 8'hd9

     MAXIMUM DATA --> 8'hd9

  Coverage metric:     100.00%
```

## Testing the coverage and checking

To confirm that the scoreboard and coverage really catch problems, temporarily make the monitor skip one address. In `MONITOR.READ_DATA` in `CLASS_PKG.sv`, uncomment the line:

```systemverilog
if (SH_ADD[J] == 6) continue;
```

The run should then print "Packets mismatched" and a coverage metric of 87.50%. Re-comment the line afterwards.

## Design notes and simplifications

- Packets are plain 8-element arrays copied directly between components by the testbench. A fully compliant UVM testbench would use sequence items, TLM ports, and FIFOs.
- Components are constructed in `new()` from an `initial` block rather than through UVM phases, and no `run_test()` or `uvm_config_db` is used.
- The packet copy happens in the testbench module because a package cannot contain hierarchical references.
