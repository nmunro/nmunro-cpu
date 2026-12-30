loadi r0, #d10
loadi r1, #d3
sdiv r0, r1, r2
store r2, [FF:0]
load r15, [FF:0]
halt
