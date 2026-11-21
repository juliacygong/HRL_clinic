/* Flat image for the CPU RAM at 0x80000000 (DCacheBenchSim maps 64 KiB there). */
MEMORY { RAM (rwx) : ORIGIN = 0x80000000, LENGTH = 64K }
ENTRY(_start)
SECTIONS {
  .text   : { *(.text.init) *(.text*) }                      > RAM
  .rodata : { *(.rodata*) }                                  > RAM
  .data   : { *(.data*) *(.sdata*) }                         > RAM
  .bss    : { _bss_start = .; *(.bss*) *(.sbss*) *(COMMON) . = ALIGN(4); _bss_end = .; } > RAM
  _stack_top = ORIGIN(RAM) + LENGTH(RAM);
}
