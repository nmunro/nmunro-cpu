;; Sum 5 + 4 + 3 + 2 + 1 into r2 (expect #d15 = #x000F)
loadi #d5, r0       ; loop counter
loadi #d1, r1       ; decrement step
loadi #d0, r2       ; running sum

loop:
    add r2, r0, r2  ; r2 += r0
    sub r0, r1, r0  ; r0 -= 1 (sets Z=1 when r0 hits 0)
    jneq loop       ; backward jump while r0 != 0

;; Z=1 now, so jeq should jump forward to ok
jeq ok
loadi #xDEAD, r3    ; skipped if jeq works

ok:
    loadi #d1, r4   ; marker: jeq worked
    jmp done
    loadi #d0, r4   ; skipped if jmp works

done:
    store r2, [FF:0]
    load [FF:0], r15
    halt
