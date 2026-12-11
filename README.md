# Sequestered Encryption on a RISC-V FPGA

**Boston University | EC551 Group Project**

A hardware–software implementation of sequestered encryption (SE) on the Digilent Nexys A7-100T FPGA. The system integrates a lightweight SIMON-128/128 cryptographic accelerator with an RVX RISC-V processor to perform arithmetic, comparisons, and sorting on encrypted data without exposing plaintext operands to ordinary CPU-visible memory during SE operations.

The interactive sorting demonstration supports physical selection between conventional plaintext computation and sequestered encryption using an FPGA slide switch, without rebuilding or reprogramming the FPGA.

## Project video and YouTube details

**Project video:** https://drive.google.com/file/d/1uck52GMcP5h2jZDYINhdIMXiSLEBCg5E/view?usp=sharing

**YouTube title:** Sequestered Encryption on a RISC-V FPGA: Secure Sorting with SIMON

**Group members:** Ritwick, Lohit, Ivan, Vinayak

**YouTube description:** This project implements sequestered encryption on a RISC-V processor using a SIMON-128/128 cryptographic accelerator on the Digilent Nexys A7 FPGA. An interactive sorting demonstration uses a physical FPGA switch to select plaintext or encrypted computation, illustrating how sensitive values can remain encrypted in CPU-visible memory while producing the same correct sorting result. Live memory inspection and clock-cycle measurements demonstrate the trade-off between data confidentiality and computational performance.

## Project Slides

https://docs.google.com/presentation/d/1DUlT1CVpx0I3_7XvdZ06_kvuPtNGvwXVssBsHGWjFY4/edit?usp=sharing

## Features

- RV32I-based RVX processor with a memory-mapped SE accelerator.
- SIMON-128/128 encryption and decryption in Verilog.
- Encrypted arithmetic, comparisons, and conditional moves.
- Interactive bubble sorting of 2–16 signed 32-bit integers.
- Physical mode selection through SW0, with LED0 indicating the selected mode.
- UART communication between the FPGA and a Python host application.
- Live memory inspection, owner-side decryption, cycle measurements, and RAM searches.
- Additional sealed-bid auction demonstration and simulation test infrastructure.

## System architecture

```mermaid
flowchart TD
    H[Python owner application] <-->|UART 115200 baud| CPU[RVX RISC-V processor]
    CPU <-->|Memory bus| RAM[8 KiB RAM]
    CPU <-->|Memory-mapped operations| SE[Sequestered encryption unit]
    SW[Physical switch SW0] --> SYNC[Two-flip-flop synchronizer]
    SYNC --> GPIO[GPIO input]
    GPIO --> CPU
    SYNC --> LED[LED0]
    subgraph Accelerator[SE accelerator internals]
        D[SIMON decryption] --> A[64-bit arithmetic and logic]
        A --> E[Fresh salt and SIMON encryption]
    end
    SE --> D
    E --> SE
```

The host acts as the data owner. In SE mode, it encrypts input values before transmitting them to the board. The processor stores and transfers ciphertexts, while the accelerator decrypts operands internally, performs the requested operation, and encrypts the result before returning it. The host decrypts returned ciphertexts for display and verification.

### SIMON cipher

The cipher implementation uses a 128-bit block, a 128-bit key, two 64-bit Feistel halves, and 68 rounds. The iterative architecture executes one cipher round per clock cycle and expands round keys after reset. Its round function uses circular rotations, AND, and XOR:

```text
F(x) = (ROL1(x) AND ROL8(x)) XOR ROL2(x)
```

A ciphertext represents a 64-bit value combined with a 64-bit salt. The SE unit supplies fresh salts using an LFSR. This is a demonstration-quality salt generator, not a cryptographically secure random source.

### Supported operations

| Operation | Function |
| --- | --- |
| ADD | Addition |
| SUB | Subtraction |
| MUL | Multiplication |
| LT | Signed less-than comparison |
| EQ | Equality comparison |
| CMOV | Conditional selection |

The SE accelerator is mapped at `0x80040000`; GPIO is mapped at `0x80020000`. The encrypted sorting vector begins at `0x1800`, with one 16-byte slot per element.

## Sorting demonstration

Plaintext mode performs a conventional compare-and-swap. In SE mode, the firmware uses one encrypted less-than operation and two encrypted conditional moves per comparison. Both compared slots are rewritten with newly encrypted results even when their logical order does not change.

For example, entering `37 13 25` produces:

| Step | Logical values |
| --- | --- |
| Initial | 37, 13, 25 |
| Compare slots 0 and 1 | 13, 37, 25 |
| Compare slots 1 and 2 | 13, 25, 37 |
| Compare slots 0 and 1 | 13, 25, 37 |

In plaintext mode the values appear directly in RAM (`00000025`, `0000000d`, `00000019` initially). In SE mode the RAM contains 128-bit ciphertexts; the rightmost display column is decrypted by the host, not read as plaintext from FPGA RAM.

| SW0 | LED0 | Mode |
| --- | --- | --- |
| OFF | OFF | Plaintext baseline |
| ON | ON | Sequestered encryption |

The switch is synchronized to the 25 MHz processor clock. The host queries the firmware for the selected mode at the beginning of each demo. Restart the host demo after changing SW0; switching midway through a sort does not change the active computation mode. The firmware still accepts explicit load-mode commands, so the switch is a demo selector rather than a security enforcement boundary.

## Repository structure

```text
EC-551group_project/
├── boards/nexys_a7/
│   ├── enc_sort/          # FPGA wrapper, constraints, firmware image, Tcl build
│   ├── auction/           # Sealed-bid auction board configuration
│   ├── hello_world/       # Basic RVX demonstration
│   └── sort/              # Conventional sorting demonstration
├── hw/
│   ├── rvx_se.v           # RVX system and memory-mapped peripherals
│   ├── se_unit.v          # SE accelerator and control FSM
│   └── simon128.v         # SIMON cipher core
├── sw/
│   ├── common/            # Shared firmware interfaces
│   └── enc_sort/          # Sorting firmware and linker/build files
├── host/
│   ├── owner.py           # Host CLI and owner-side demo
│   ├── se.py              # Python cryptographic reference model
│   └── gui.py             # GUI implementation
├── tests/                # RTL testbenches and simulation scripts
└── rvx/                  # RVX Git submodule
```

## Getting started

### Requirements

- Digilent Nexys A7-100T (`xc7a100tcsg324-1`) and USB data cable.
- AMD Vivado with Artix-7 device support (hardware demo tested with Vivado 2024.1).
- Git, Python 3, and PySerial.
- CMake, Make, and a RISC-V GCC toolchain supporting `rv32izicsr` / `ilp32` only if rebuilding firmware.

### 1. Clone the repository

```bash
git clone --recursive -b fpga-mode-switch https://github.com/ritwick-arch/EC-551group_project.git
cd EC-551group_project
```

For an existing checkout, switch to the desired branch after saving local changes, pull the latest commits, and initialize the submodule:

```bash
git switch fpga-mode-switch
git pull
git submodule update --init --recursive
```

### 2. Generate the FPGA bitstream

Open Vivado and use its Tcl Console. Replace the example repository path with your own, using forward slashes.

```tcl
set REPO C:/Users/yourname/EC-551group_project
catch {close_project}
source $REPO/boards/nexys_a7/enc_sort/create_project.tcl
launch_runs impl_1 -to_step write_bitstream -jobs 8
wait_on_run impl_1
puts [get_property STATUS [get_runs impl_1]]
puts "WNS = [get_property STATS.WNS [get_runs impl_1]] ns"
```

Verify that bitstream generation completes and worst negative slack (WNS) is nonnegative before programming. The board's 100 MHz clock is divided by four to operate the processor and accelerator at 25 MHz.

### 3. Program the FPGA

Connect and power on the board. In the Vivado Tcl Console:

```tcl
catch {set_param labtools.enable_cs_server false}
open_hw_manager
connect_hw_server
open_hw_target
set dev [lindex [get_hw_devices xc7a100t*] 0]
current_hw_device $dev
set_property PROGRAM.FILE [get_property DIRECTORY [current_project]]/enc_sort_nexys_a7.runs/impl_1/enc_sort_nexys_a7.bit $dev
program_hw_devices $dev
```

Confirm the DONE LED lights up. Toggle SW0 and check that LED0 follows it.

### 4. Run the host demo

Install PySerial on the computer connected to the board:

```bash
python -m pip install pyserial
```

Find the serial port in Windows PowerShell:

```powershell
[System.IO.Ports.SerialPort]::GetPortNames()
```

Unplug and reconnect the board if necessary to identify its port. On Linux or macOS, `python -m serial.tools.list_ports` can help identify the serial device.

From the repository root, with SW0 OFF, run:

```powershell
python host/owner.py demo --port COM5
```

Replace `COM5` with the actual port. Enter `37 13 25` when prompted. Press Enter for each step, or enter `a` to auto-play. Once the demo completes, turn SW0 ON and repeat the command with the same values. Both runs should return `13 25 37`.

To auto-play from the beginning:

```bash
python host/owner.py demo --port COM5 --auto 0.5 37 13 25
```

## Hardware validation

Both sorting modes were successfully demonstrated on the physical FPGA using the same six-element input. The observed results were:

| Metric | Plaintext | SE |
| --- | ---: | ---: |
| Correct sorted result | Yes | Yes |
| Compare-and-swap steps | 15 | 15 |
| Measured cycles per step | 18 | 1318 |
| Time per step at 25 MHz | 0.72 µs | 52.72 µs |
| Original values found in 8 KiB RAM search | All six | None |
| Key found in RAM search | Not evaluated | No |
| CPU readback of SE operand registers | Not evaluated | All zero |

Both modes returned `-31222 777 999 2026 4272 5150`. The encrypted path required approximately 73.2 times as many cycles per step in this build. Both paths exhibited constant measured step timing for this particular experiment; the results do not establish a plaintext timing leak or universal resistance to timing attacks.

These measurements demonstrate functional correctness and the difference in CPU-visible RAM exposure for the tested inputs, not a formal security proof.

## Rebuilding firmware (optional)

The FPGA project includes a prebuilt `enc_sort.hex`, so a firmware rebuild is not necessary for the supplied demo. After editing the firmware, rebuild and copy the updated image before regenerating the bitstream.

Example on macOS with Homebrew:

```bash
brew install cmake riscv64-elf-gcc riscv64-elf-binutils
make -C sw/enc_sort release TOOLCHAIN_PREFIX=riscv64-elf-
cp sw/enc_sort/build/enc_sort.hex boards/nexys_a7/enc_sort/enc_sort.hex
```

For other environments, use the appropriate RISC-V toolchain prefix. The toolchain must support 32-bit RISC-V output. If changing compilers, clear the old firmware build directory first with `make -C sw/enc_sort clean`.

## Testing and simulation

The repository provides Python reference tests, RTL testbenches, and board simulation scripts. From the repository root on a compatible development environment (such as BU SCC):

```bash
python3 -m pytest host
tests/run.sh simon128_tb tests/simon128_tb.v hw/simon128.v
python3 tests/gen_se_vectors.py
tests/run.sh se_unit_tb tests/se_unit_tb.v hw/se_unit.v hw/simon128.v
tests/run_demo.sh 31337 -4242 999 4242
```

These are repository-provided test commands; the hardware results above are separate from simulation test results.

## Additional demonstration: sealed-bid auction

The repository also includes an encrypted auction example. Build and program the auction board configuration using `boards/nexys_a7/auction/create_project.tcl`, then run:

```bash
python host/owner.py auction --port COM5 120 340 275
```

The expected result is bidder 2 winning at 340. This is a separate demonstration from the physical-switch sorting bitstream.

## Troubleshooting

| Issue | Suggested action |
| --- | --- |
| Python not recognized | Install Python for the current user, enable PATH, and reopen the terminal. |
| Waiting for the board | Verify the COM port, close other serial applications, and press CPU RESET. |
| Serial port cannot be opened | Confirm the port exists and is not in use. |
| LED0 does not follow SW0 | Verify the updated branch and bitstream were used. |
| Mode command fails | Confirm the updated firmware image was included in the bitstream. |
| Negative WNS | Investigate timing violations before programming. |
| Small values found during encrypted RAM search | Inspect their addresses; firmware constants may coincide with input values. |

See `boards/nexys_a7/enc_sort/LAB_STEPS.md` for the original lab workflow; its older automatic two-mode behavior predates the switch-based host changes.

## Limitations and future work

- The demonstration uses a fixed key embedded in hardware and the host model; access to the bitstream or source can expose it.
- LFSR-generated salts are not cryptographically secure random values.
- Confidentiality is the design objective; authentication, integrity, and replay protection are not provided.
- The RAM search and timing observations do not establish resistance to all side channels, physical attacks, or malicious hardware.
- Future work could include secure key provisioning, a cryptographically secure salt generator, authenticated ciphertexts, broader side-channel testing, and accelerator performance optimization.

## Acknowledgments

Developed as a group project for EC551 at Boston University. The project builds on the RVX RISC-V processor and LibSteel firmware library by their respective contributors. The SIMON cipher is based on the published SIMON family of lightweight block ciphers.
