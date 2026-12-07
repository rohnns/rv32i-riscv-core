# RV32I Pipeline Core

A five-stage RISC-V core in Verilog with operand forwarding,
load-use stalls, and branch flushing.

## Run it

Install Icarus Verilog and Make. Install GTKWave to view the waveform.

```sh
make test
make view
```

The testbenches check instruction results, pipeline hazards, and traps.
In the waveform, the `add` at PC `0x18` waits one cycle for the preceding
load, then receives the value through forwarding and writes `21` to `x5`.

## Project layout

- `rtl/` — processor core and datapath modules
- `tb/` — testbenches, assembly programs, and GTKWave preset
- `fpga/basys3/` — board wrapper, pin constraints, and Vivado build script

<img width="1600" height="500" alt="rv32i-wiring-sheet" src="https://github.com/user-attachments/assets/c27f961a-aacd-4ec5-9f8c-b1691a4b86ed" />

The Basys 3 design passed synthesis and post-synthesis simulation.
Timing closure and testing on a physical board are still pending.
