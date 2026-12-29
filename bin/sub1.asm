loadi r0, #xFFFF
loadi r1, #x00FF
sub r0, r1, r2
store r2, [FF:0]
load r15, [FF:0]
halt
