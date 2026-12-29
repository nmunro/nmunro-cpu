loadi r0, FF
loadi r1, FF
add r0, r1, r2
store r2, [FF:0]
load r15, [FF:0]
halt
