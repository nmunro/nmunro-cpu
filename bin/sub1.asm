.code

loadi #xFFFF, r0
loadi #x00FF, r1
sub r0, r1, r2
store r2, [FF:0]
load [FF:0], r15
halt
