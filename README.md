# AMBA AHB Master Controller — Verilog HDL

![Language](https://img.shields.io/badge/Language-Verilog%20%2F%20SystemVerilog-blue?style=flat-square)
![Protocol](https://img.shields.io/badge/Protocol-AMBA%20AHB-orange?style=flat-square)
![Status](https://img.shields.io/badge/Simulation-Passing-brightgreen?style=flat-square)
![Verification](https://img.shields.io/badge/Verification-Custom%20SV%20Testbench-purple?style=flat-square)
![Domain](https://img.shields.io/badge/Domain-RTL%20Design%20%7C%20SoC%20%7C%20FPGA-teal?style=flat-square)

---

## Overview

This project presents an **AMBA AHB (Advanced High-performance Bus) Master Controller** designed in **Verilog HDL** and verified using a custom **SystemVerilog**-based verification environment.

The design targets SoC and FPGA prototyping use cases where an AHB master is required to initiate and manage data transfers over the AHB bus. The implementation follows AMBA AHB protocol concepts, supporting read and write operations with single and burst transfer modes, including incrementing and wrapping burst types.

The testbench was built alongside the RTL to catch protocol violations and corner cases.

---

## Features

### AHB Master FSM
The master is driven by a finite state machine that manages the AHB transfer lifecycle:

| State     | Description                                                   |
|-----------|---------------------------------------------------------------|
| `IDLE`    | Bus is inactive; master holds HTRANS = IDLE                   |
| `NONSEQ`  | First beat of a burst or a single transfer                    |
| `SEQ`     | Subsequent beats in a burst transfer                          |
| `BUSY`    | Master temporarily unable to transfer; bus held               |
| `ERROR`   | HRESP error detected; transfer aborted                        |

### Address Generation Unit
- Aligned address generation based on transfer size (`HSIZE`)
- **Incrementing burst** address generation (INCR4 / INCR8 / INCR16)
- **Wrapping burst** address generation (WRAP4 / WRAP8 / WRAP16) with correct wrap boundary calculation

### Burst Controller
Manages burst sequencing and completion detection with beat counting for all supported burst types:

| Burst Type | Beats | Address Mode |
|------------|-------|--------------|
| `SINGLE`   | 1     | —            |
| `INCR4`    | 4     | Incrementing |
| `INCR8`    | 8     | Incrementing |
| `INCR16`   | 16    | Incrementing |
| `WRAP4`    | 4     | Wrapping     |
| `WRAP8`    | 8     | Wrapping     |
| `WRAP16`   | 16    | Wrapping     |

### Data Path
- **Write data pipelining**: HWDATA is registered one cycle after the address phase, consistent with AHB protocol timing
- **Read data capture**: HRDATA sampled on the rising edge of HCLK when HREADY is asserted

---

## Architecture

The design is split into three modular RTL blocks coordinated by a top-level master wrapper:

```
┌─────────────────────────────────────────────────────┐
│                  AHB Master Top                     │
│                                                     │
│  ┌──────────────┐  ┌──────────────┐  ┌──────────┐   │
│  │  Master FSM  │  │ Address Gen  │  │  Burst   │   │
│  │              │◄─┤     Unit     │◄─┤Controller│   │
│  │ IDLE→NONSEQ  │  │              │  │          │   │
│  │ →SEQ→BUSY    │  │ Aligned Addr │  │ Beat Cnt │   │
│  │ →ERROR       │  │ INCR / WRAP  │  │ Compl.   │   │
│  └──────┬───────┘  └──────────────┘  └──────────┘   │
│         │                                           │
│  ┌──────▼───────────────────────────────────────┐   │
│  │               Data Path                      │   │
│  │   Write Pipeline (1-cycle delay)             │   │
│  │   Read Capture (HREADY gated)                │   │
│  └──────────────────────────────────────────────┘   │
└─────────────────────────────────────────────────────┘
              │                     ▲
              ▼                     │
           AHB Bus / Slave (DUT / BFM)
```

**Key design decisions:**
- The FSM, Address Generator, and Burst Controller are kept as separate modules to allow independent reuse, testing, and future extension.
- Write data is pipelined by one clock cycle to match the AHB address/data phase separation defined by the protocol.

---

## Protocol Signals

| Signal    | Direction | Width  | Description                                    |
|-----------|-----------|--------|------------------------------------------------|
| `HCLK`    | Input     | 1      | AHB system clock                               |
| `HRESETn` | Input     | 1      | Active-low reset                               |
| `HADDR`   | Output    | 32     | Transfer address                               |
| `HWDATA`  | Output    | 32     | Write data (pipelined one cycle after address) |
| `HRDATA`  | Input     | 32     | Read data from slave                           |
| `HTRANS`  | Output    | 2      | Transfer type (IDLE / BUSY / NONSEQ / SEQ)     |
| `HWRITE`  | Output    | 1      | Transfer direction (1 = write, 0 = read)       |
| `HREADY`  | Input     | 1      | Slave ready signal                             |
| `HRESP`   | Input     | 2      | Slave response (OKAY / ERROR)                  |
| `HBURST`  | Output    | 3      | Burst type                                     |
| `HSIZE`   | Output    | 3      | Transfer size (byte / halfword / word)         |
| `HGRANT`  | Input     | 1      | Bus grant from arbiter                         |

---

## Verification

### Test Scenarios

| Test Scenario                    | Status  |
|----------------------------------|---------|
| Single write transaction         | ✅ Pass |
| Single read transaction          | ✅ Pass |
| INCR4 / INCR8 / INCR16 bursts    | ✅ Pass |
| WRAP4 / WRAP8 / WRAP16 bursts    | ✅ Pass |
| Burst completion detection       | ✅ Pass |
| Address sequencing (INCR)        | ✅ Pass |
| Address wrapping (WRAP boundary) | ✅ Pass |
| Write-data pipeline timing       | ✅ Pass |
| HREADY wait-state insertion      | ✅ Pass |
| HRESP ERROR handling             | ✅ Pass |

### Coverage Results

Constrained-random regressions were run over multiple seeds and merged into a single database. Results are for the DUT, with testbench code excluded.

<img width="1745" height="1143" alt="coverage summary" src="https://github.com/user-attachments/assets/19648f4f-5426-4211-87d6-b14afb8baac8" />

| Coverage Type        | Result      |
|----------------------|-------------|
| Functional Coverage  | 100%        |
| Statement            | 97.14%      |
| Branch               | 96.61%      |
| FEC Expression       | 100%        |
| FEC Condition        | 95.23%      |
| Toggle               | 66.69%      |
| FSM (States / Trans) | 100% / 100% |
| Assertions           | 100% passing |
| **Total (average across coverage types)** | **94.46%** |

### SystemVerilog Assertions
Protocol assertions are bound to the DUT and check HTRANS behavior during wait states and BUSY/SEQ sequencing. All assertions are covered and pass across the merged regression.

### Toggle Coverage
Toggle coverage is the lowest metric. Some of the gap comes from bits that are constant or unused in the RTL, for example upper address bits beyond the supported range and tied-off control bits. The remainder reflects limited address and data variety in the regression, and widening the randomization is the next step.
