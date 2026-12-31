;; Truth-table inputs: each 4-bit nibble tests (1,1) (1,0) (0,1) (0,0)
loadi r0, #b1100110011001100
loadi r1, #b1010101010101010

and r0, r1, r2   ; expect 1000100010001000 (#x8888)
or  r0, r1, r3   ; expect 1110111011101110 (#xEEEE)
xor r0, r1, r4   ; expect 0110011001100110 (#x6666)
not r0, r5       ; expect 0011001100110011 (#x3333)

;; Complementary masks & identities
loadi r6, #b1111000011110000
loadi r7, #b0000111100001111

and r6, r7, r8   ; expect 0000000000000000 (#x0000) disjoint -> 0
or  r6, r7, r9   ; expect 1111111111111111 (#xFFFF) complementary -> all 1s
xor r6, r6, r10  ; expect 0000000000000000 (#x0000) self-xor -> 0
xor r6, r9, r11  ; expect 0000111100001111 (#x0F0F) xor #xFFFF == not

;; Bit-testing preview (MSB mask like sprite rendering)
loadi r12, #b1000000000000000

and r0, r12, r13 ; expect 1000000000000000 (#x8000) MSB of r0 is 1
and r4, r12, r14 ; expect 0000000000000000 (#x0000) MSB of r4 is 0 (leaves Z=1)

halt
