loadi r0, #x2
loadi r1, #x4
mul r0, r1, r2
store r2, [FF:0]
load r15, [FF:0]
halt
