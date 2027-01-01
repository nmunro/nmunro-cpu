.code

loadi #x2, r0
loadi #x4, r1
mul r0, r1, r2
store r2, [FF:0]
load [FF:0], r15
halt
