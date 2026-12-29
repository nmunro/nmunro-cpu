loadi r0, #xFF
loadi r1, #xFF
add r0, r1, r2
store r2, [FF:0]
load r15, [FF:0]
halt
