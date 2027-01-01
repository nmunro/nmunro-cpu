.code

loadi #d-10, r0
loadi #d2, r1
div r0, r1, r2
store r2, [FF:0]
load [FF:0], r15
halt
