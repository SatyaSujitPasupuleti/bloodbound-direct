// Apple clang 16 emits an out-of-line arm64 probe with the byte count in x9.
// Visit each page down to the new stack pointer before the caller adjusts sp.
.text
.globl "_inline-asm"
.p2align 2
"_inline-asm":
    mov x16, sp
    sub x17, x16, x9
1:
    sub x16, x16, #4096
    cmp x16, x17
    b.ls 2f
    ldrb wzr, [x16]
    b 1b
2:
    ldrb wzr, [x17]
    ret
