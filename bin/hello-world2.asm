clrscr

;; Centered message on Row 5 (cols 27..52: #x1AB..#x1C4)
loadi r0, #x48
vstore r0, [1A:B]
loadi r0, #x65
vstore r0, [1A:C]
loadi r0, #x6C
vstore r0, [1A:D]
vstore r0, [1A:E]
loadi r0, #x6F
vstore r0, [1A:F]
loadi r0, #x20
vstore r0, [1B:0]
loadi r0, #x6D
vstore r0, [1B:1]
loadi r0, #x79
vstore r0, [1B:2]
loadi r0, #x20
vstore r0, [1B:3]
loadi r0, #x64
vstore r0, [1B:4]
loadi r0, #x65
vstore r0, [1B:5]
loadi r0, #x61
vstore r0, [1B:6]
loadi r0, #x72
vstore r0, [1B:7]
loadi r0, #x2C
vstore r0, [1B:8]
loadi r0, #x20
vstore r0, [1B:9]
loadi r0, #x49
vstore r0, [1B:A]
loadi r0, #x20
vstore r0, [1B:B]
loadi r0, #x6D
vstore r0, [1B:C]
loadi r0, #x69
vstore r0, [1B:D]
loadi r0, #x73
vstore r0, [1B:E]
vstore r0, [1B:F]
loadi r0, #x20
vstore r0, [1C:0]
loadi r0, #x79
vstore r0, [1C:1]
loadi r0, #x6F
vstore r0, [1C:2]
loadi r0, #x75
vstore r0, [1C:3]
loadi r0, #x21
vstore r0, [1C:4]

;; 1-bit sprite renderer setup (Rows 10..18, cols 35..45)
loadi r1, #x80      ; cyan background pixel
loadi r3, #x8000    ; MSB test mask (bit 15)
loadi r14, #x343    ; Row 10, col 35 (#x320 + 35)

;; Draw all 9 heart rows via subroutine calls
loadi r0, #b0010000010000000   ;   #     #
call draw_row
loadi r0, #b0111000111000000   ;  ###   ###
call draw_row
loadi r0, #b1111000111100000   ; ####   ####
call draw_row
loadi r0, #b1111111111100000   ; ###########
call draw_row
loadi r0, #b0111111111000000   ;  #########
call draw_row
loadi r0, #b0011111110000000   ;   #######
call draw_row
loadi r0, #b0001111100000000   ;    #####
call draw_row
loadi r0, #b0000111000000000   ;     ###
call draw_row
loadi r0, #b0000010000000000   ;      #
call draw_row

halt

;; Subroutine: draws 16-bit bitmap in r0 starting at video address r14,
;; then advances r14 down by one screen row (80 columns).
draw_row:
    addi r14, #d0, r2       ; r2 = current row cursor (copy r14)

bit_loop:
    and r0, r3, r7          ; test bit 15 of r0 (Z=1 if 0)
    jeq skip_pixel
    vstorei r1, r2          ; draw cyan pixel at video[r2]

skip_pixel:
    addi r2, #d1, r2        ; cursor += 1
    lsh r0, #d1, r0         ; shift next pixel into bit 15 (Z=1 when done)
    jneq bit_loop

    addi r14, #d80, r14     ; next row start += 80
    ret
