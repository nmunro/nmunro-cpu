.data

msg:
    dc.b "Hello hunni, I miss you!", #x00

.code

clrscr

;; Print centered message on Row 5 (cols 27..50: #x1AB..#x1C2)
lea     msg, r0
loadi   #x1AB, r1               ; Row 5, col 27 (#x190 + 27)
call    print_str

;; 1-bit sprite renderer setup (Rows 10..18, cols 35..45)
loadi   #x80, r1                ; cyan background pixel
loadi   #x8000, r3              ; bit-15 threshold
loadi   #x343, r14              ; Row 10, col 35 (#x320 + 35)

;; Draw all 9 heart rows via subroutine calls
loadi   #b0010000010000000, r0  ;   #     #
call    draw_row
loadi   #b0111000111000000, r0  ;  ###   ###
call    draw_row
loadi   #b1111000111100000, r0  ; ####   ####
call    draw_row
loadi   #b1111111111100000, r0  ; ###########
call    draw_row
loadi   #b0111111111000000, r0  ;  #########
call    draw_row
loadi   #b0011111110000000, r0  ;   #######
call    draw_row
loadi   #b0001111100000000, r0  ;    #####
call    draw_row
loadi   #b0000111000000000, r0  ;     ###
call    draw_row
loadi   #b0000010000000000, r0  ;      #
call    draw_row

halt

;; Subroutine: prints null-terminated string at r0 into video RAM starting at r1.
print_str:
    loadbi  r0, r2              ; r2 = user[r0] (sets Z=1 on #x00)
    jeq     print_done
    vstorei r2, r1              ; write ASCII char to video[r1]
    addi    r0, #d1, r0         ; next char
    addi    r1, #d1, r1         ; next screen cell
    jmp     print_str

print_done:
    ret

;; Subroutine: draws 16-bit bitmap in r0 starting at video address r14,
;; then advances r14 down by one screen row (80 columns).
draw_row:
    cp      r14, r2             ; r2 = current row cursor

bit_loop:
    cmp     r0, r3              ; bit 15 is 0 when unsigned r0 < #x8000
    jlt     skip_pixel
    vstorei r1, r2              ; draw cyan pixel at video[r2]

skip_pixel:
    addi    r2, #d1, r2         ; cursor += 1
    lsh     r0, #d1, r0         ; shift next pixel into bit 15 (Z=1 when done)
    jneq    bit_loop
    addi    r14, #d80, r14      ; next row start += 80
    ret
