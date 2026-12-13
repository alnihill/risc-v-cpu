# macOS Quickstart

## Installation

In both of these cases you'll have to deal with Apple's annoying permission system. If you choose the manual route, you'll be dealing with it a *lot*. If you're unfamiliar, what happens is macOS prompts you the first time you run unverified code with two options: don't run or move to trash. You need to go into **Privacy & Security** settings to then mark the file as allowed, then try running it again. Only after all of that will it give you the option to approve execution.

### Homebrew (Recommended)

1. [Install Homebrew](https://brew.sh) if you don't already have it.
2. Install Java if you don't have it: `brew install --cask temurin`.
3. You'll need my [fork of Digital](https://github.com/alnihill/Digital/releases/latest). This implements a few additional components that allow the CPU to be debugged, among other things. Click the hyperlink, download the latest release, and extract it somewhere.
4. We need a compiler that supports RISC-V. The Makefile is configured to look for `riscv64-elf-gcc`, which you can install with: `brew install riscv64-elf-gcc`.
5. We also need a version of `gdb` with RISC-V support. Run: `brew install riscv64-elf-gdb`.
6. My Digital fork uses a special program called OpenOCD for facilitating debugging. Install this with `brew install openocd`. If you launch Digital from Finder instead of a terminal, it won't see Homebrew's `PATH`, so either start Digital from a terminal or point Digital to the `openocd` executable (run `which openocd`) in Digital settings (**Edit > Settings > Advanced**).

   <img src="images/macos-digital-settings-openocd.png" alt="Digital Settings OpenOCD path" width="370">
7. And of course, you'll need a copy of this repo! Either `git clone https://github.com/alnihill/risc-v-cpu.git` or head to **Code > Download ZIP** in GitHub.

### Manual

1. If you don't have Java, download it [here](https://adoptium.net/temurin/releases) and install it.
2. You'll need my [fork of Digital](https://github.com/alnihill/Digital/releases/latest).
3. Download the Darwin version of [the RISC-V GCC xPack](https://github.com/xpack-dev-tools/riscv-none-elf-gcc-xpack/releases/latest). If you are on Apple Silicon, this will be the one ending in `darwin-arm64.tar.gz`. If you have an Intel CPU, this will end in `darwin-x64.tar.gz`. Extract this somewhere nice. Edit your `~/.zshrc` (or `~/.bashrc` if you use bash instead of zsh) to include `export PATH="[path to the bin directory of the extracted archive]:$PATH"`. Restart your shell and give `riscv-none-elf-gcc` a spin.
4. The version of `gdb` you'll need is bundled with the xPack you installed for `gcc`. Run `riscv-none-elf-gdb` and sort through the security errors.
5. Download the correct Darwin version of [the RISC-V OpenOCD xPack](https://github.com/xpack-dev-tools/openocd-xpack/releases/latest). Extract it somewhere. You can add its `bin` directory to the path just like what you did with `gcc` (if you launch Digital from a terminal), or you can point Digital to the `openocd` executable in Digital settings (required if you open Digital from Finder). Whatever you want.
6. And of course, you'll need a copy of this repo! Either `git clone https://github.com/alnihill/risc-v-cpu.git` or head to **Code > Download ZIP** in GitHub.

## Usage

### Running the CPU

Open a terminal and navigate to your copy of this repository. Run `make firmware` to build the firmware for the CPU (which you only need do once). Then, open `RV5-PROCESSOR.dig` in Digital and start the simulation. It should create a terminal-like window and print some text. This is the CPU in action!

<img src="images/macos-running-cpu.png" alt="RV5-PROCESSOR simulation running in Digital" width="720">

### Running programs on the CPU

Of course, a CPU that does nothing is boring. Why don't you write some assembly for it? When you're done, run `make <your .s/.asm file>`. This will produce an output called `<your file's name>.bin`. To try it out, run the simulation and enter the command: `load <your file's name>.bin` (for example: you write `main.s`, you run `make main.s`, you get `main.bin`, you run the sim and enter `load main.bin` into the console).

<img src="images/macos-running-program.png" alt="Loading and running a program in the Digital terminal" width="460">

### Debugging your program

Oh no! Your program isn't working as expected. Or maybe you just want to look around its internals at runtime. Either way, `gdb` has you covered.

1. Run your `gdb` command (`riscv64-elf-gdb` for Homebrew, or `riscv-none-elf-gdb` for manual) in a terminal in the root directory of the repository and then start the sim.
2. Then, tell `gdb`: `target extended-remote localhost:3333`. This will connect your debugger and pause the CPU.
3. If you run `layout asm` you'll get to see the instruction you halted on. Right now, it will just be somewhere in the firmware.
4. Instead of calling `load <your file's name>.bin` inside the simulation's console, run `load <your file's name>.elf` inside GDB. Then run `add-symbol-file <your file's name>.elf`. (Note the `.elf`. Also, it is important to note that this file path is relative to where `gdb` was started.)

<img src="images/macos-gdb-debug.png" alt="Debugging a program with GDB in assembly TUI mode" width="600">
