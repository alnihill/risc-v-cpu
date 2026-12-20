OUTPUT_ARCH(riscv)

ENTRY(_firmware_start)

SECTIONS
{
  /* The real entrypoint is at 0x0 */
  . = 0x0;
  .text.firmware.entry : {
    *(.text.firmware.entry)
  }
  .text.firmware.predebug : {
    *(.text.firmware.predebug)
  }

  /* The debug rom will always live at exactly 0x310 */
  . = 0x410;
  .debug_rom : {
    KEEP(*(.debug_rom))
  }

  /* data0 needs to be at a location smaller than 0x1000.
     For now, this is 0x418.
  */
  _trap_sp = 0x41c;

  /* The c code is placed after all of that */
  . = 0x420;
  .text : {
    *(.text .text.*)
  }
  . = ALIGN(4);
  .rodata : {
    *(.rodata .rodata.*)
  }
  . = ALIGN(4);
  .data : {
    *(.data .data.*)
    *(.sdata .sdata.*)
  }
  . = ALIGN(4);
  .bss : {
    _bss_start = .;
    *(.sbss .sbss.*)
    *(.bss .bss.*)
    *(COMMON)
    _bss_end = .;
  }

  _stack_top = 0x0FC00;
  _kernel_stack_top = 0x10000;
}