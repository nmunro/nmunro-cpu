;; Demo & verification for addi and subi (unsigned 8-bit immediate 0..255)

;; 1. Non-destructive & in-place addi / subi

.code

loadi #d100, r0         ; r0 = 100 (#x0064)
addi  r0, #d80, r1      ; r1 = 180 (#x00B4), r0 stays 100
addi  r1, #d1, r1       ; r1 = 181 (#x00B5)
subi  r1, #d81, r2      ; r2 = 100 (#x0064), r1 stays 181

;; 2. Countdown loop using subi + addi (no constant registers needed!)
loadi #d5, r3           ; loop counter = 5
loadi #d0, r4           ; accumulator = 0
loop:
    addi r4, #d10, r4   ; r4 += 10
    subi r3, #d1, r3    ; r3 -= 1 (sets Z=1 on 0)
    jneq loop           ; ends with r3 = 0, r4 = 50 (#x0032)

;; 3. Signed overflow boundaries
loadi #x7FFF, r5        ; +32767
addi  r5, #d1, r5       ; r5 = #x8000 (-32768, V=1, N=1)

loadi #x8000, r6        ; -32768
subi  r6, #d1, r6       ; r6 = #x7FFF (+32767, V=1, C=1)

;; 4. Unsigned underflow / borrow check (final flags)
loadi #d0, r7
subi  r7, #d1, r7       ; r7 = #xFFFF (-1, N=1, C=0 [borrow], Z=0, V=0)

halt
