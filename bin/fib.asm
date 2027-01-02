;;; Runs the Fibonacci sequence (up to a limit)

.data
msg:
    dc.b "The total is: ", #x00

.code
clrscr
lea msg, r0
loadi #x000, r1
call print_str

loadi #d0, r0
loadi #d1, r1

loop:
    add r0, r1, r0
    swap r0, r1
    jo end
    jmp loop

end:
    loadi #d10, r4              ; Modding the total by 10 gives the last digit
    loadi #d0, r5               ; Counter over the length of the digits in the number
    call extract_number
    halt

print_str:
    loadbi  r0, r2              ; r2 = user[r0] (sets Z=1 on #x00)
    jeq     print_done
    vstorei r2, r1              ; write ASCII char to video[r1]
    addi    r0, #d1, r0         ; next char
    addi    r1, #d1, r1         ; next screen cell
    jmp     print_str

print_done:
    copy r1, r15
    ret

extract_number:
    mod r0, r4, r6
    addi r6, #d48, r6           ; Add the ascii offset to convert integer to string
    push r6                     ; Push the string onto the stack
    addi r5, #d1, r5            ; Increment the digit counter
    div r0, r4, r0              ; Now that we modded and got the last digit we must actually divide the number to get the next digit
    jneq extract_number

display_number:
    pop r2
    vstorei r2, r15
    addi r15, #d1, r15
    subi r5, #d1, r5
    jneq display_number
    ret
