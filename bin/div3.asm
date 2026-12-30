loadi r0, #d-10
loadi r1, #d2
div r0, r1, r2
store r2, [FF:0]
load r15, [FF:0]
halt
