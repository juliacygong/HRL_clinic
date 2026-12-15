/* GENERATED from SocParams 'zcu216-qick-1q-2loop-s32' by riscq.map — do not edit. */
ENTRY(_start)
MEMORY { RAM (rwx) : ORIGIN = 0x80000000, LENGTH = 16384 }
SECTIONS {
  .text   : { KEEP(*(.text.init)) *(.text*) } > RAM
  .rodata : { *(.rodata*) *(.srodata*) } > RAM
  .data   : { *(.data*) *(.sdata*) } > RAM
  .bss (NOLOAD) : {
    . = ALIGN(4);
    __bss_start = .;
    *(.bss*) *(.sbss*) *(COMMON)
    . = ALIGN(4);
    __bss_end = .;
  } > RAM
  /DISCARD/ : { *(.eh_frame*) *(.comment) *(.riscv.attributes) }
  _end = .;
  __stack_top = ORIGIN(RAM) + LENGTH(RAM);
  ASSERT(_end <= __stack_top - 1024, "riscq: program overflows RAM (1 KB stack reserve)")
}
