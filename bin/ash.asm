loadi r0, #b0000000000001000
loadi r1, #b1000000000001000

ash r0, #x1, r15
ash r0, #x-1, r14

lsh r0, #x1, r13
lsh r0, #x-1, r12

ash r1, #x1, r11
ash r1, #x-1, r10

lsh r1, #x1, r9
lsh r1, #x-1, r8

halt
