.code

loadi #d10, r0
loadi #d3, r1
smod r0, r1, r2
store r2, [FF:0]
load [FF:0], r15
halt
