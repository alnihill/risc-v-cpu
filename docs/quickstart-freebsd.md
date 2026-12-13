# FreeBSD Quickstart

## Installation

1. If you don't have Java, you can install it with `sudo pkg install openjdk21`.
2. Get a copy of my [Digital fork](https://github.com/alnihill/Digital/releases/latest).
3. We need a compiler that supports RISC-V. The Makefile is configured to look for `riscv64-none-elf-gcc`, which you can install with: `sudo pkg install riscv64-none-elf-gcc`.
4. We also need a version of `gdb` with RISC-V support. Run: `sudo pkg install gdb`.
5. Get a copy of OpenOCD with `sudo pkg install openocd`.
6. If you don't have `gmake`, run: `sudo pkg install gmake`.
7. And of course, grab a copy of this repo! Either `git clone https://github.com/alnihill/risc-v-cpu.git` or head to **Code > Download ZIP** in GitHub.

## Usage

### Running the CPU

Open a terminal and navigate to your copy of this repository. Run `gmake firmware` to build the firmware for the CPU (which you only need do once). Then, open `RV5-PROCESSOR.dig` in Digital and start the simulation. It should create a terminal-like window and print some text. This is the CPU in action!

<img src="images/freebsd-running-cpu.png" alt="RV5-PROCESSOR simulation running in Digital" width="720">

### Running programs on the CPU

Of course, a CPU that does nothing is boring. Why don't you write some assembly for it? When you're done, run `gmake <your .s/.asm file>`. This will produce an output called `<your file's name>.bin`. To try it out, run the simulation and enter the command: `load <your file's name>.bin` (for example: you write `main.s`, you run `gmake main.s`, you get `main.bin`, you run the sim and enter `load main.bin` into the console).

<img src="images/freebsd-running-program.png" alt="Loading and running a program in the Digital terminal" width="450">

### Debugging your program

Oh no! Your program isn't working as expected. Or maybe you just want to look around its internals at runtime. Either way, `gdb` has you covered.

1. Run `gdb` in a terminal in the root directory of the repository and then start the sim.
2. Then, tell `gdb`: `target extended-remote localhost:3333`. This will connect your debugger and pause the CPU.
3. If you run `layout asm` you'll get to see the instruction you halted on. Right now, it will just be somewhere in the firmware.
4. Instead of calling `load <your file's name>.bin` inside the simulation's console, run `load <your file's name>.elf` inside GDB. Then run `add-symbol-file <your file's name>.elf`. (Note the `.elf`. Also, it is important to note that this file path is relative to where `gdb` was started.)

<img src="images/freebsd-gdb-debug.png" alt="Debugging a program with GDB in assembly TUI mode" width="600">
