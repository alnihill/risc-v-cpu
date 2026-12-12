ifeq ($(OS),Windows_NT)
  IS_CMD := $(if $(findstring Windows_NT,$(shell echo %OS%)),1,0)
else
  IS_CMD := 0
endif

ifeq ($(IS_CMD),1)
  DEVNULL ?= nul
  MKDIR_P  = if not exist "$(subst /,\,$(1))" mkdir "$(subst /,\,$(1))"
  RMDIR_P  = if exist "$(subst /,\,$(1))" rmdir /s /q "$(subst /,\,$(1))"
  RM_F     = if exist "$(subst /,\,$(1))" del /f /q "$(subst /,\,$(1))"
else
  DEVNULL ?= /dev/null
  MKDIR_P  = mkdir -p $(1)
  RMDIR_P  = rm -rf $(1)
  RM_F     = rm -f $(1)
endif

PREFIXES ?= riscv64-unknown-elf- riscv64-none-elf- riscv64-elf- \
            riscv32-unknown-elf- riscv32-none-elf- riscv32-elf- \
            riscv-none-elf- riscv-none-embed- \
            riscv64-linux-gnu- riscv32-linux-gnu-

ifneq ($(MAKECMDGOALS),clean)
  ifeq ($(CROSS_COMPILE),)
    ifeq ($(IS_CMD),1)
      CROSS_COMPILE := $(firstword $(shell for %p in ($(PREFIXES)) do @where.exe %pgcc >nul 2>nul && @echo %p))
    else
      CROSS_COMPILE := $(firstword $(shell for p in $(PREFIXES); do command -v "$${p}gcc" >/dev/null 2>&1 && { printf '%s\n' "$$p"; break; }; done))
    endif
  endif

  ifeq ($(CROSS_COMPILE),)
    XPACK_GCC := $(lastword $(wildcard \
      $(HOME)/Library/xPacks/@xpack-dev-tools/riscv-none-elf-gcc/*/.content/bin/riscv-none-elf-gcc \
      $(HOME)/.local/xPacks/@xpack-dev-tools/riscv-none-elf-gcc/*/.content/bin/riscv-none-elf-gcc \
      $(HOME)/opt/xPacks/@xpack-dev-tools/riscv-none-elf-gcc/*/.content/bin/riscv-none-elf-gcc \
      $(APPDATA)/xPacks/@xpack-dev-tools/riscv-none-elf-gcc/*/.content/bin/riscv-none-elf-gcc.exe \
      $(USERPROFILE)/AppData/Roaming/xPacks/@xpack-dev-tools/riscv-none-elf-gcc/*/.content/bin/riscv-none-elf-gcc.exe \
      $(USERPROFILE)/Downloads/xpack-riscv-none-elf-gcc-*/bin/riscv-none-elf-gcc.exe \
      C:/xpack-riscv-none-elf-gcc-*/bin/riscv-none-elf-gcc.exe))
    ifneq ($(XPACK_GCC),)
      CROSS_COMPILE := $(dir $(XPACK_GCC))riscv-none-elf-
    endif
  endif

  ifeq ($(CROSS_COMPILE),)
    $(error No RISC-V toolchain found in PATH; set CROSS_COMPILE or install riscv64-elf-gcc / gcc-riscv64-unknown-elf)
  endif

  # GCC 12 split Zicsr out of rv32i; GCC < 12 rejects -march=rv32i_zicsr.
  GCC_MAJOR   := $(firstword $(subst ., ,$(shell "$(CROSS_COMPILE)gcc" -dumpversion 2>$(DEVNULL))))
  MARCH       ?= $(if $(filter 1 2 3 4 5 6 7 8 9 10 11,$(GCC_MAJOR)),rv32i,rv32i_zicsr)
  # Binutils 2.39+ warns on RWX segments; older ld rejects the flag.
  LD_WARN_RWX ?= $(if $(findstring --no-warn-rwx-segments,$(shell "$(CROSS_COMPILE)ld" --help 2>$(DEVNULL))),--no-warn-rwx-segments,)
endif

# -fno-pic avoids GOT loads if CROSS_COMPILE resolves to a *-linux-gnu- toolchain.
CC      := "$(CROSS_COMPILE)gcc" -march=$(MARCH) -mabi=ilp32 -fno-pic
LD      := "$(CROSS_COMPILE)ld" -m elf32lriscv $(LD_WARN_RWX)
OBJCOPY := "$(CROSS_COMPILE)objcopy"
OBJDUMP := "$(CROSS_COMPILE)objdump"

ASM_GOALS := $(filter %.s %.S %.asm %.ASM,$(MAKECMDGOALS))
DIGITAL_JAR ?= ../Digital.jar
.PHONY: all firmware test clean $(ASM_GOALS)

all: firmware

firmware: firmware-out/firmware.bin

test: firmware
	@bash tests/run.sh "$(DIGITAL_JAR)"

firmware-out/firmware.bin: firmware/firmware.c firmware/shell.c firmware/firmware.ld firmware/common.h
	@$(call MKDIR_P,firmware-out)
	$(CC) -ffreestanding -nostdlib -Ifirmware -g -Os -c firmware/firmware.c -o firmware-out/firmware.o
	$(CC) -ffreestanding -nostdlib -Ifirmware -g -O3 -c firmware/shell.c -o firmware-out/shell.o
	$(LD) -T firmware/firmware.ld firmware-out/firmware.o firmware-out/shell.o -o firmware-out/firmware.elf
	$(OBJCOPY) -O binary firmware-out/firmware.elf firmware-out/firmware.bin
	$(OBJDUMP) -d firmware-out/firmware.elf > firmware-out/firmware.asm
	@echo Built: firmware-out/firmware.bin

define ASSEMBLE
	$(CC) -g -x assembler-with-cpp -I"$(dir $(subst \,/,$(1)))" -I. -I"local/fixed labs" -c "$(1)" -o "$(basename $(1)).o"
	$(LD) -T link.ld "$(basename $(1)).o" -o "$(basename $(1)).elf"
	$(OBJCOPY) -O binary "$(basename $(1)).elf" "$(basename $(1)).bin"
	@$(call RM_F,$(basename $(1)).o)
	@echo Built: $(basename $(1)).bin
endef

%.bin: %.s link.ld
	$(call ASSEMBLE,$<)
%.bin: %.S link.ld
	$(call ASSEMBLE,$<)
%.bin: %.asm link.ld
	$(call ASSEMBLE,$<)
%.bin: %.ASM link.ld
	$(call ASSEMBLE,$<)

$(ASM_GOALS):
	$(call ASSEMBLE,$@)

clean:
	@$(call RMDIR_P,firmware-out)
	@$(call RM_F,tests/*.elf)
	@$(call RM_F,tests/*.bin)
	@$(call RM_F,tests/*.o)
