# Linux Quickstart

## Installation

### Debian-based (Debian, Ubuntu, Linux Mint, etc.)

> **Note:** Apparently, the OpenOCD that ships on Debian-based systems does not support JTAG VPI. Supposedly the one on Linuxbrew is fine... or you can get around this issue by swapping `GdbServerVPI` and `RV5-TAP-VPI` in the debug module out for the non-VPI variants. (If you do so, remember to configure the `GdbServer` component to expect `riscv`!)

<img src="images/linux-gdbserver.png" alt="Swapping GdbServerVPI and RV5-TAP-VPI for GdbServer and RV5-TAP configured for riscv" width="720">

1. If you don't have Java: `sudo apt install default-jre`.
2. Get a copy of my [Digital fork](https://github.com/alnihill/Digital/releases/latest).
3. Install everything else: `sudo apt install gcc-riscv64-unknown-elf gdb-multiarch openocd make`.
4. Don't forget to download or clone this repo!

### Arch-based (Arch, Manjaro)

1. If you don't have Java: `sudo pacman -S jdk-openjdk`.
2. Get a copy of my [Digital fork](https://github.com/alnihill/Digital/releases/latest).
3. Grab important stuff: `sudo pacman -S riscv64-elf-gcc riscv64-elf-gdb openocd make`.
4. Finally, download or clone this repo!

## Usage

### Running the CPU

Open a terminal and navigate to your copy of this repository. Run `make firmware` to build the firmware for the CPU (which you only need do once). Then, open `RV5-PROCESSOR.dig` in Digital and start the simulation. It should create a terminal-like window and print some text. This is the CPU in action!

<img src="images/running-cpu.png" alt="RV5-PROCESSOR simulation running in Digital" width="720">

### Running programs on the CPU

Of course, a CPU that does nothing is boring. Why don't you write some assembly for it? When you're done, run `make <your .s/.asm file>`. This will produce an output called `<your file's name>.bin`. To try it out, run the simulation and enter the command: `load <your file's name>.bin` (for example: you write `main.s`, you run `make main.s`, you get `main.bin`, you run the sim and enter `load main.bin` into the console).

<img src="images/running-program.png" alt="Loading and running a program in the Digital terminal" width="450">

### Debugging your program

Oh no! Your program isn't working as expected. Or maybe you just want to look around its internals at runtime. Either way, `gdb` has you covered.

1. Run your `gdb` command (`gdb-multiarch` on Debian-based, or `riscv64-elf-gdb` on Arch-based) in a terminal in the root directory of the repository and then start the sim.
2. Then, tell `gdb`: `target extended-remote localhost:3333`. This will connect your debugger and pause the CPU.
3. If you run `layout asm` you'll get to see the instruction you halted on. Right now, it will just be somewhere in the firmware.
4. Instead of calling `load <your file's name>.bin` inside the simulation's console, run `load <your file's name>.elf` inside GDB. Then run `add-symbol-file <your file's name>.elf`. (Note the `.elf`. Also, it is important to note that this file path is relative to where `gdb` was started.)

<img src="images/gdb-debug.png" alt="Debugging a program with GDB in assembly TUI mode" width="600">
