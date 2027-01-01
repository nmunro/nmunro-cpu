.code

loadi #xFF, r0
loadi #xFF, r1
add r0, r1, r2
store r2, [FF:0]
load [FF:0], r15
halt
