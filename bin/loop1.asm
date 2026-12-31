;; Sum 5 + 4 + 3 + 2 + 1 into r2 (expect #d15 = #x000F)
loadi r0, #d5       ; loop counter
loadi r1, #d1       ; decrement step
loadi r2, #d0       ; running sum

loop:
    add r2, r0, r2  ; r2 += r0
    sub r0, r1, r0  ; r0 -= 1 (sets Z=1 when r0 hits 0)
    jneq loop       ; backward jump while r0 != 0

;; Z=1 now, so jeq should jump forward to ok
jeq ok
loadi r3, #xDEAD    ; skipped if jeq works

ok:
    loadi r4, #d1   ; marker: jeq worked
    jmp done
    loadi r4, #d0   ; skipped if jmp works

done:
    store r2, [FF:0]
    load r15, [FF:0]
    halt
