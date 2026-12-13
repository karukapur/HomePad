// Static Linux AArch64 guest. Check PID 1 and uname, return a distinctive status.
.global _start
_start:
    mov x8, #172
    svc #0
    cmp x0, #1
    b.ne failed
    sub sp, sp, #512
    mov x0, sp
    mov x8, #160
    svc #0
    cbnz x0, failed
    ldr w1, [sp]
    mov w2, #0x694c
    movk w2, #0x756e, lsl #16
    cmp w1, w2
    b.ne failed
    ldrb w1, [sp,#4]
    cmp w1, #120
    b.ne failed
    mov x0, #42
    b done
failed:
    mov x0, #1
done:
    mov x8, #93
    svc #0
