OUTPUT_ARCH(riscv)

ENTRY(_start)

SECTIONS
{
  . = 0x4001000;

  . = ALIGN(4);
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
    *(.sbss .sbss.*)
    *(.bss .bss.*)
    *(COMMON)
  }
}
