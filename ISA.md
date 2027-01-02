# NMunro 16-Bit Teaching CPU — Instruction Set Architecture (ISA)

A 16-bit, big-endian, fixed-width load/store teaching CPU inspired by Motorola 68k and ARM.

---

## 1. Architecture Overview

| Property | Value |
|---|---|
| Word size | 16 bits (`#x0000`–`#xFFFF`, signed `-32768`–`+32767` in two's complement) |
| Endianness | Big-endian (high byte at `addr`, low byte at `addr + 1`) |
| Instruction width | Fixed 4 bytes (`[opcode, arg1, arg2, arg3]`) |
| General registers | 16 × 16-bit (`r0`–`r15`) |
| Special registers | `PC` (Program Counter), `SP` (Stack Pointer), `Status` (16-bit CCR) |
| Address space | 4,096 bytes (`#x000`–`#xFFF`, 12-bit addresses) |
| Display | 80 × 24 character framebuffer (`#x000`–`#x77F`, 1 byte per cell) |

### Status Register (`Status` / CCR)

| Bit | Flag | Name | Meaning |
|---|---|---|---|
| `0` | `Z` | Zero | Result is `0` (or comparison is equal / true) |
| `1` | `C` | Carry | Unsigned carry-out (`add`/`mul`) or no-borrow (`sub`) |
| `2` | `V` | Overflow | Signed two's complement overflow |
| `3` | `N` | Negative | Copy of bit 15 of the 16-bit result |
| `8` | `H` | Halt | CPU stops executing when set to `1` |

---

## 2. Memory Map (MMU Regions)

Memory is partitioned into three regions enforced by the MMU (`cpu/mmu`). Accessing an address outside the instruction's allowed region halts the CPU with `memory-out-of-bounds-error`.

| Region | Mode | Range | Size | Purpose |
|---|---|---|---|---|
| Video RAM | `:video` | `#x000`–`#x7FF` | 2,048 B | 80×24 text display (`#x000`–`#x77F`, row stride `#x50` = 80) + 128 B spare (`#x780`–`#x7FF`) |
| Stack RAM | `:stack` | `#x800`–`#xBFF` | 1,024 B | 512 × 16-bit words; `SP` starts at `#x800` and grows **upward** |
| User RAM | `:user` | `#xC00`–`#xFFF` | 1,024 B | Program instructions (`PC` starts at `#xC00`, up to 256 instructions) and user data |

### Video Cell Encoding
Each byte in `:video` memory represents one character cell:
- **Bits 0–6 (`#x00`–`#x7F`)**: 7-bit ASCII code (`#x00` renders as space)
- **Bit 7 (`#x80`)**: cyan background highlight (`#x80` alone draws a solid cyan block; `#x80 | ascii` draws highlighted text)

---

## 3. Assembly Syntax & Encoding

- **Comments**: `;` to end of line
- **Labels**: `label_name:` on its own line (case-insensitive, resolves to its byte address in `:user` RAM, emits 0 bytes)
- **Instructions**: `mnemonic op1, op2, ...` (mnemonics and registers are case-insensitive)
- **Padding**: every instruction is padded on the right with `#x00` bytes to exactly 4 bytes

### Operand Kinds

| Kind | Assembly Syntax | Bytes | Example | Encoded Bytes |
|---|---|---|---|---|
| `:reg` | `r0`–`r15` | 1 | `r15` | `0F` |
| `:addr` | `[XX:Y]` (`offset` `00`–`FF`, `cell` `0`–`F`) | 2 | `[FF:0]` (`#xFF0`) | `FF 00` |
| `:byte` | `#b`/`#o`/`#d`/`#x` literal (`-128..255`) | 1 | `#x-1` | `FF` |
| `:word` | `#b`/`#o`/`#d`/`#x` literal (`-32768..65535`) | 2 | `#d10` | `00 0A` |
| `:label` | Label name defined with `name:` | 2 | `loop` (`#x0C0C`) | `0C 0C` |

---

## 4. Instruction Set Reference

> **Status key**: **Done** = implemented and verified; **Planned** = reserved in `*operators*` (`@TODO`).
> **Flags column**: `Z C V N` shows which flags are updated (`*` = computed, `0` = cleared to `0`, `-` = unchanged).

### 4.1 System

| Opcode | Mnemonic | Operands | Encoding | Flags (`Z C V N`) | Status | Description |
|---|---|---|---|---|---|---|
| `#x00` | `halt` | `()` | `00 00 00 00` | `- - - -` | **Done** | Sets the Halt flag (bit 8 of `Status`) to `1` and stops execution. |

```asm
halt
```

---

### 4.2 Memory & Data Movement

| Opcode | Mnemonic | Operands | Encoding | Flags (`Z C V N`) | Status | Description |
|---|---|---|---|---|---|---|
| `#x02` | `load` | `[XX:Y], r_dst` | `02 XX 0Y r_dst` | `- - - -` | **Done** | Loads a 16-bit big-endian word from `:user` RAM at `[XX:Y]` and `[XX:Y]+1` into `r_dst`. |
| `#x03` | `store` | `r_src, [XX:Y]` | `03 r_src XX 0Y` | `- - - -` | **Done** | Stores `r_src` (16-bit big-endian) into `:user` RAM at `[XX:Y]` and `[XX:Y]+1`. |
| `#x04` | `loadi` | `word, r_dst` | `04 hi lo r_dst` | `- - - -` | **Done** | Loads a 16-bit immediate literal directly into `r_dst`. |
| `#x1F` | `copy` | `r_src, r_dst` | `1F r_src r_dst 00` | `- - - -` | **Done** | Copies the 16-bit value of `r_src` into `r_dst` (`r_src` unchanged). |
| `#x20` | `swap` | `r1, r2` | `20 r1 r2 00` | `- - - -` | **Done** | Swaps the 16-bit values of `r1` and `r2`. |
| `#x2A` | `lea` | `label, r_dst` | `2A hi lo r_dst` | `- - - -` | **Done** | Load Effective Address: loads the 16-bit address of `label` into `r_dst` (pointer for iteration). |
| `#x2B` | `loadbi` | `r_addr, r_dst` | `2B r_addr r_dst 00` | `* - - -` | **Done** | Load Byte Indirect: reads 1 byte from `:user` RAM at address `r_addr` into `r_dst` (zero-extended) and sets `Z = 1` if byte is `0`. |

```asm
loadi #x1234, r0        ; r0 = #x1234
store r0, [FF:0]        ; user[#xFF0..#xFF1] = #x12, #x34
load  [FF:0], r15       ; r15 = #x1234

;; Pointer iteration (pairs with dc.b):
lea    msg, r0          ; r0 = &msg
loadbi r0, r2           ; r2 = user[r0] (sets Z=1 on null terminator #x00)
```

---

### 4.3 Video

| Opcode | Mnemonic | Operands | Encoding | Flags (`Z C V N`) | Status | Description |
|---|---|---|---|---|---|---|
| `#x01` | `clrscr` | `()` | `01 00 00 00` | `- - - -` | **Done** | Fills all of `:video` RAM (`#x000`–`#x7FF`) with ASCII space (`#x20`). |
| `#x05` | `vload` | `[XX:Y], r_dst` | `05 XX 0Y r_dst` | `- - - -` | **Done** | Reads 1 byte from `:video` RAM at `[XX:Y]` into `r_dst` (zero-extended to 16 bits). |
| `#x06` | `vstore` | `r_src, [XX:Y]` | `06 r_src XX 0Y` | `- - - -` | **Done** | Writes the lower 8 bits of `r_src` to `:video` RAM at direct address `[XX:Y]`. |
| `#x07` | `vstorei` | `r_src, r_addr` | `07 r_src r_addr 00` | `- - - -` | **Done** | Writes the lower 8 bits of `r_src` to `:video` RAM at the address held in `r_addr`. |

```asm
clrscr
loadi   #x41, r0        ; 'A'
vstore  r0, [00:0]      ; draw 'A' at top-left (Row 0, Col 0)
vload   [00:0], r3      ; r3 = #x0041

loadi   #x80, r1        ; solid cyan block
loadi   #x345, r2       ; Row 10, Col 37
vstorei r1, r2          ; draw cyan block at video[r2]
```

---

### 4.4 Control Flow & Subroutines

`PC` is incremented by `4` before `execute` runs, so conditional jumps simply overwrite `PC` when taken and do nothing when not taken. `call` pushes the already-advanced `PC` onto `:stack` and jumps; `ret` pops it back into `PC`.

| Opcode | Mnemonic | Operands | Encoding | Flags (`Z C V N`) | Status | Description |
|---|---|---|---|---|---|---|
| `#x08` | `jmp` | `label` | `08 hi lo 00` | `- - - -` | **Done** | Unconditional jump: `PC = label`. |
| `#x09` | `jeq` | `label` | `09 hi lo 00` | `- - - -` | **Done** | Jump if equal / zero: `PC = label` when `Z = 1`. |
| `#x0A` | `jneq` | `label` | `0A hi lo 00` | `- - - -` | **Done** | Jump if not equal / non-zero: `PC = label` when `Z = 0`. |
| `#x0B` | `call` | `label` | `0B hi lo 00` | `- - - -` | **Done** | Pushes return `PC` onto `:stack` (`SP += 2`), then sets `PC = label`. |
| `#x0C` | `ret` | `()` | `0C 00 00 00` | `- - - -` | **Done** | Pops 16-bit return address from `:stack` (`SP -= 2`) into `PC`. |
| `#x22` | `jgt` | `label` | `22 hi lo 00` | `- - - -` | **Done** | Jump if unsigned `r1 > r2` (`C = 1` and `Z = 0`). |
| `#x23` | `jlt` | `label` | `23 hi lo 00` | `- - - -` | **Done** | Jump if unsigned `r1 < r2` (`C = 0` and `Z = 0`). |
| `#x24` | `jgte` | `label` | `24 hi lo 00` | `- - - -` | **Done** | Jump if unsigned `r1 >= r2` (`C = 1`). |
| `#x25` | `jlte` | `label` | `25 hi lo 00` | `- - - -` | **Done** | Jump if unsigned `r1 <= r2` (`C = 0` or `Z = 1`). |
| `#x26` | `jsgt` | `label` | `26 hi lo 00` | `- - - -` | **Done** | Jump if signed `r1 > r2` (`N = V` and `Z = 0`). |
| `#x27` | `jsgte` | `label` | `27 hi lo 00` | `- - - -` | **Done** | Jump if signed `r1 >= r2` (`N = V`). |
| `#x28` | `jslt` | `label` | `28 hi lo 00` | `- - - -` | **Done** | Jump if signed `r1 < r2` (`N != V` and `Z = 0`). |
| `#x29` | `jslte` | `label` | `29 hi lo 00` | `- - - -` | **Done** | Jump if signed `r1 <= r2` (`N != V` or `Z = 1`). |

```asm
loadi #d5, r0
loadi #d1, r1
loop:
    sub  r0, r1, r0     ; r0 -= 1 (sets Z=1 when r0 reaches 0)
    jneq loop           ; keep looping while r0 != 0
call finish
halt

finish:
    loadi #xCAFE, r15
    ret
```

---

### 4.5 Stack

The stack occupies `:stack` (`#x800`–`#xBFF`) and grows upward from `#x800`. Each operation transfers one 16-bit big-endian word (2 bytes). Pushing past `#xBFE` or popping below `#x800` raises `memory-out-of-bounds-error`.

| Opcode | Mnemonic | Operands | Encoding | Flags (`Z C V N`) | Status | Description |
|---|---|---|---|---|---|---|
| `#x0D` | `push` | `r_src` | `0D r_src 00 00` | `- - - -` | **Done** | Writes `r_src` (2 bytes) at `SP` and increments `SP` by `2`. |
| `#x0E` | `pop` | `r_dst` | `0E r_dst 00 00` | `- - - -` | **Done** | Decrements `SP` by `2` and loads the 2 bytes at `SP` into `r_dst`. |

```asm
my_func:
    push r7             ; preserve caller's r7 on top of return address
    loadi #d42, r7
    add  r0, r7, r0
    pop  r7             ; restore r7 before returning
    ret
```

---

### 4.6 Bitwise & Negation

| Opcode | Mnemonic | Operands | Encoding | Flags (`Z C V N`) | Status | Description |
|---|---|---|---|---|---|---|
| `#x0F` | `and` | `r1, r2, r_dst` | `0F r1 r2 r_dst` | `* 0 0 *` | **Done** | Bitwise AND: `r_dst = r1 & r2`. |
| `#x10` | `or` | `r1, r2, r_dst` | `10 r1 r2 r_dst` | `* 0 0 *` | **Done** | Bitwise OR: `r_dst = r1 \| r2`. |
| `#x11` | `xor` | `r1, r2, r_dst` | `11 r1 r2 r_dst` | `* 0 0 *` | **Done** | Bitwise XOR: `r_dst = r1 ^ r2`. |
| `#x12` | `not` | `r_src, r_dst` | `12 r_src r_dst 00` | `* 0 0 *` | **Done** | Bitwise NOT (one's complement): `r_dst = ~r_src`. |
| `#x13` | `neg` | `r_src, r_dst` | `13 r_src r_dst 00` | `* 0 * *` | **Done** | Arithmetic negation (two's complement): `r_dst = (~r_src + 1) & #xFFFF`. Sets `V = 1` only when `r_src = #x8000` (`-32768`). |

```asm
loadi #b1100110011001100, r0
loadi #b1010101010101010, r1
and   r0, r1, r2        ; r2 = #x8888
or    r0, r1, r3        ; r3 = #xEEEE
xor   r0, r1, r4        ; r4 = #x6666
not   r0, r5            ; r5 = #x3333
neg   r5, r6            ; r6 = #xCCCD (-#x3333)
```

---

### 4.7 Arithmetic ALU

All arithmetic wraps to 16 bits (`#xFFFF`).
- `sub` is implemented via the adder as `r1 + (~r2) + 1`, so `C = 1` means **no borrow** (unsigned `r1 >= r2`).
- `div`/`mod` are **unsigned**; `sdiv`/`smod` are **signed** two's complement using Common Lisp's paired **floored** division (`floor` + `mod`, satisfying `dividend = divisor * quotient + remainder`).
- Dividing or modding by `0` raises `zero-division-error` and halts the CPU.
- `sdiv` sets `V = 1` on the single signed 16-bit overflow case: `#x8000 / #xFFFF` (`-32768 / -1`, wrapping to `#x8000`).

| Opcode | Mnemonic | Operands | Encoding | Flags (`Z C V N`) | Status | Description |
|---|---|---|---|---|---|---|
| `#x14` | `add` | `r1, r2, r_dst` | `14 r1 r2 r_dst` | `* * * *` | **Done** | `r_dst = (r1 + r2) & #xFFFF`. |
| `#x15` | `sub` | `r1, r2, r_dst` | `15 r1 r2 r_dst` | `* * * *` | **Done** | `r_dst = (r1 - r2) & #xFFFF` via `r1 + (~r2) + 1`. |
| `#x16` | `mul` | `r1, r2, r_dst` | `16 r1 r2 r_dst` | `* * * *` | **Done** | `r_dst = (r1 * r2) & #xFFFF`. `C` = unsigned overflow, `V` = signed overflow. |
| `#x17` | `div` | `r1, r2, r_dst` | `17 r1 r2 r_dst` | `* 0 0 *` | **Done** | Unsigned quotient: `r_dst = floor(r1 / r2)`. Traps on `r2 = 0`. |
| `#x18` | `sdiv` | `r1, r2, r_dst` | `18 r1 r2 r_dst` | `* 0 * *` | **Done** | Signed floored quotient: `r_dst = floor(signed(r1) / signed(r2))`. Traps on `r2 = 0`. |
| `#x19` | `mod` | `r1, r2, r_dst` | `19 r1 r2 r_dst` | `* 0 0 *` | **Done** | Unsigned remainder: `r_dst = r1 mod r2`. Traps on `r2 = 0`. |
| `#x1A` | `smod` | `r1, r2, r_dst` | `1A r1 r2 r_dst` | `* 0 0 *` | **Done** | Signed floored remainder: `r_dst = signed(r1) mod signed(r2)`. Traps on `r2 = 0`. |
| `#x1D` | `addi` | `r_src, byte, r_dst` | `1D r_src byte r_dst` | `* * * *` | **Done** | Add unsigned 8-bit immediate (`0`–`255`): `r_dst = (r_src + byte) & #xFFFF`. |
| `#x1E` | `subi` | `r_src, byte, r_dst` | `1E r_src byte r_dst` | `* * * *` | **Done** | Subtract unsigned 8-bit immediate (`0`–`255`): `r_dst = (r_src - byte) & #xFFFF`. |

```asm
loadi #d-10, r0
loadi #d3, r1
sdiv  r0, r1, r2        ; r2 = -4 (#xFFFC), N=1
smod  r0, r1, r3        ; r3 = +2 (#x0002), since 3 * -4 + 2 = -10

addi  r4, #d80, r4      ; advance pointer by 80 (no scratch register needed)
subi  r5, #d1, r5       ; decrement counter (sets Z=1 when r5 reaches 0)
```

---

### 4.8 Shifts

Both shifts take a **signed 8-bit immediate** count (`byte`): positive shifts **left**, negative shifts **right**. Shifting left by `>= 16` yields `#x0000`.

| Opcode | Mnemonic | Operands | Encoding | Flags (`Z C V N`) | Status | Description |
|---|---|---|---|---|---|---|
| `#x1B` | `ash` | `r_src, byte, r_dst` | `1B r_src byte r_dst` | `* 0 0 *` | **Done** | Arithmetic shift: left fills `0`s; right **sign-extends** bit 15. |
| `#x1C` | `lsh` | `r_src, byte, r_dst` | `1C r_src byte r_dst` | `* 0 0 *` | **Done** | Logical shift: fills vacated bits with `0` in **both** directions. |

```asm
loadi #b1000000000001000, r0   ; #x8008 (-32760 signed / 32776 unsigned)
ash   r0, #d-1, r1             ; r1 = #xC004 (1100000000000100, sign kept)
lsh   r0, #d-1, r2             ; r2 = #x4004 (0100000000000100, 0-filled)
lsh   r0, #d1,  r3             ; r3 = #x0010 (top bit dropped, 0-filled)
```

---

### 4.9 Comparison

`cmp` subtracts `r1 - r2` and discards the result, setting `Z`, `C`, `V`, and `N` for any of the conditional jumps in Section 4.4 (`jeq`, `jneq`, `jgt`..`jlte`, `jsgt`..`jslte`).

| Opcode | Mnemonic | Operands | Encoding | Flags (`Z C V N`) | Status | Description |
|---|---|---|---|---|---|---|
| `#x21` | `cmp` | `r1, r2` | `21 r1 r2 00` | `* * * *` | **Done** | Compares `r1` and `r2` via `r1 - r2` (updates `Z C V N`, discards result). |

```asm
loadi #d-5, r0
loadi #d3, r1
cmp   r0, r1            ; -5 - 3 -> N=1, V=0 (N != V)
jslt  is_less           ; branches!
```

---

### 4.10 Assembler Directives

Directives are handled by `cpu/compiler` at assembly time and emit raw bytes rather than 4-byte opcodes.

| Directive | Syntax | Status | Description |
|---|---|---|---|
| `.code` | `.code` | **Done** | Switches output to the code section (default; emitted first starting at `#xC00`). |
| `.data` | `.data` | **Done** | Switches output to the data section (automatically relocated after all `.code` lines). |
| `dc.b` | `dc.b "text", #x00` | **Done** | Emits raw ASCII string bytes and/or byte literals into `:user` RAM at the current address. |
| `dc.w` | `dc.w #x1234, #b...` | *Planned* | Emits 16-bit big-endian words into `:user` RAM (useful for sprite/lookup tables). |

---

## 5. Runtime Traps & Errors

All runtime traps log to the TUI Debug Log and set the `HALT` flag:

| Condition | Package | Cause |
|---|---|---|
| `illegal-instruction-error` | `cpu/instruction-set` | Unknown or unimplemented opcode fetched |
| `memory-out-of-bounds-error` | `cpu/mmu` | Address outside `#x000`–`#xFFF`, wrong region for instruction, or stack overflow/underflow |
| `zero-division-error` | `cpu/alu` | `div`, `sdiv`, `mod`, or `smod` with divisor `0` |

---

## 6. Complete Example: 1-Bit Sprite Renderer (`call` / `ret` / `copy` / `cmp` / `jlt` / `addi` / `lsh` / `vstorei`)

```asm
clrscr

loadi #x80, r1                  ; cyan pixel
loadi #x8000, r3                ; bit-15 threshold
loadi #x343, r14                ; Row 10, Col 35

loadi #b0010000010000000, r0    ;   #     #
call  draw_row
loadi #b0111000111000000, r0    ;  ###   ###
call  draw_row
halt

draw_row:
    copy    r14, r2             ; cursor = row start
bit_loop:
    cmp     r0, r3              ; bit 15 is 0 when unsigned r0 < #x8000
    jlt     skip_pixel
    vstorei r1, r2              ; draw cyan pixel
skip_pixel:
    addi    r2, #d1, r2         ; cursor += 1
    lsh     r0, #d1, r0         ; next bit (Z=1 when no 1-bits left)
    jneq    bit_loop
    addi    r14, #d80, r14      ; next row += 80
    ret
```

---

## 7. Building & Running Programs

```sh
make                    # Compile any out-of-date bin/*.asm -> bin/*.bin
make rebuild            # Clean and recompile all bin/*.asm in one SBCL session
make run-hello-world    # Compile (if needed) and run bin/hello-world.bin
make run                # Boot CPU with no program
make clean              # Remove all bin/*.bin files
make test               # Run Rove test suite
```
