(uiop:define-package cpu/instruction-set
  (:use #:cl)
  (:shadow #:load)
  (:export #:*operators*
           #:split-word
           #:join-word
           #:illegal-instruction-error))

(in-package #:cpu/instruction-set)

(define-condition illegal-instruction-error (error)
  ((instruction :initarg :instruction :initform nil :reader instruction))
  (:report (lambda (c stream)
             (declare (ignore c))
             (format stream "Illegal instruction"))))

(defun split-word (word)
  "Splits a word, returns values as upper then lower"
  (check-type word (or (signed-byte 16) (unsigned-byte 16)))

  (values (ldb (byte 8 8) word) (ldb (byte 8 0) word)))

(defun join-word (b1 b2)
  "join a word from two bytes"
  (check-type b1 (unsigned-byte 8))
  (check-type b2 (unsigned-byte 8))

  (logior (ash b1 8) b2))

(defun %push-word (core word)
  "Push the address in a register into 2 bytes of stack memory, word is the register value"
  (multiple-value-bind (high low)
        (split-word word)
    (cpu/mmu:write-address (cpu/core:memory core) (cpu/core:sp core) :stack high)
    (cpu/mmu:write-address (cpu/core:memory core) (1+ (cpu/core:sp core)) :stack low)
    (setf (cpu/core:sp core) (+ (cpu/core:sp core) 2))))

(defun %pop-word (core)
  "Pop 2 bytes off the stack and return the joined address to be put in a register"
  (let* ((new-sp (- (cpu/core:sp core) 2))
         (high (cpu/mmu:read-address (cpu/core:memory core) new-sp :stack))
         (low (cpu/mmu:read-address (cpu/core:memory core) (1+ new-sp) :stack)))
    (setf (cpu/core:sp core) new-sp)
    (join-word high low)))

(defun %unsigned-gte-p (core)
  (cpu/core:carry core))

(defun %signed-gte-p (core)
  (eql (cpu/core:negative core) (cpu/core:overflow core)))

(defparameter *operators*
  '((:halt . ())
    (:clrscr . ())
    (:load . (:addr :reg))
    (:store . (:reg :addr))
    (:loadi . (:word :reg))
    (:vload . (:addr :reg))
    (:vstore . (:reg :addr))
    (:vstorei . (:reg :reg))
    (:jmp . (:label))
    (:jeq . (:label))
    (:jneq . (:label))
    (:call . (:label))
    (:ret . ())
    (:push . (:reg))
    (:pop . (:reg))
    (:and . (:reg :reg :reg))
    (:or . (:reg :reg :reg))
    (:xor . (:reg :reg :reg))
    (:not . (:reg :reg))
    (:neg . (:reg :reg))
    (:add . (:reg :reg :reg))
    (:sub . (:reg :reg :reg))
    (:mul . (:reg :reg :reg))
    (:div . (:reg :reg :reg))
    (:sdiv . (:reg :reg :reg))
    (:mod . (:reg :reg :reg))
    (:smod . (:reg :reg :reg))
    (:ash . (:reg :byte :reg))
    (:lsh . (:reg :byte :reg))
    (:addi . (:reg :byte :reg))
    (:subi . (:reg :byte :reg))
    (:copy . (:reg :reg))
    (:swap . (:reg :reg))
    (:cmp . (:reg :reg))
    (:jgt . (:label))
    (:jlt . (:label))
    (:jgte . (:label))
    (:jlte . (:label))
    (:jsgt . (:label))
    (:jsgte . (:label))
    (:jslt . (:label))
    (:jslte . (:label))
    (:lea . (:label :reg))
    (:loadbi . (:reg :reg))
    (:jc . (:label))
    (:jnc . (:label))
    (:jo . (:label))
    (:jno . (:label))))

(defmethod cpu/core:decode ((core cpu/core:cpu) (operator integer))
  (declare (ignore core))
  (car (nth operator *operators*)))

(defmethod cpu/core:execute ((core cpu/core:cpu) (op (eql :halt)) arg1 arg2 arg3)
  "halt -- Sets HALT flag and stops execution"
  (declare (ignore op))
  (declare (ignore arg1))
  (declare (ignore arg2))
  (declare (ignore arg3))
  (setf (cpu/core:halt core) 1))

(defmethod cpu/core:execute ((core cpu/core:cpu) (op (eql :load)) arg1 arg2 arg3)
  "load [<offset>:<cell>], <r_dst> -- Loads 16-bit big-endian word from :user RAM into r_dst"
  (declare (ignore op))
  (check-type arg1 (unsigned-byte 8))
  (check-type arg2 (integer 0 15))
  (check-type arg3 (integer 0 15))

  (let* ((memory (logior (ash arg1 4) arg2))
         (register (nth arg3 (cpu/core:registers core)))
         (high (cpu/mmu:read-address (cpu/core:memory core) memory :user))
         (low (cpu/mmu:read-address (cpu/core:memory core) (1+ memory) :user)))
    (cpu/register:set-value register (join-word high low))))

(defmethod cpu/core:execute ((core cpu/core:cpu) (op (eql :loadi)) arg1 arg2 arg3)
  "loadi <word>, <r_dst> -- Loads 16-bit immediate (arg1=hi, arg2=lo) into r_dst"
  (declare (ignore op))
  (check-type arg1 (unsigned-byte 8))
  (check-type arg2 (unsigned-byte 8))
  (check-type arg3 (integer 0 15))

  (let* ((register (nth arg3 (cpu/core:registers core)))
         (value (join-word arg1 arg2)))
    (cpu/register:set-value register value)))

(defmethod cpu/core:execute ((core cpu/core:cpu) (op (eql :store)) arg1 arg2 arg3)
  "store <r_src>, [<offset>:<cell>] -- Stores 16-bit big-endian word from r_src into :user RAM"
  (declare (ignore op))
  (check-type arg1 (integer 0 15))
  (check-type arg2 (unsigned-byte 8))
  (check-type arg3 (integer 0 15))

  (let* ((memory (logior (ash arg2 4) arg3))
         (register (nth arg1 (cpu/core:registers core))))
    (multiple-value-bind (high low)
        (split-word (cpu/register:get-value register))
      (cpu/mmu:write-address (cpu/core:memory core) memory :user high)
      (cpu/mmu:write-address (cpu/core:memory core) (1+ memory) :user low))))


(defmethod cpu/core:execute ((core cpu/core:cpu) (op (eql :vload)) arg1 arg2 arg3)
  "vload [<offset>:<cell>], <r_dst> -- Loads 1 byte from :video RAM into r_dst (zero-extended)"
  (declare (ignore op))
  (check-type arg1 (unsigned-byte 8))
  (check-type arg2 (integer 0 15))
  (check-type arg3 (integer 0 15))

  (let* ((register (nth arg3 (cpu/core:registers core)))
         (memory (cpu/mmu:read-address (cpu/core:memory core) (logior (ash arg1 4) arg2) :video)))
    (cpu/register:set-value register memory)))

(defmethod cpu/core:execute ((core cpu/core:cpu) (op (eql :vstore)) arg1 arg2 arg3)
  "vstore <r_src>, [<offset>:<cell>] -- Writes lower 8 bits of r_src to :video RAM"
  (declare (ignore op))
  (check-type arg1 (integer 0 15))
  (check-type arg2 (unsigned-byte 8))
  (check-type arg3 (integer 0 15))

  (let* ((memory (logior (ash arg2 4) arg3))
         (register (nth arg1 (cpu/core:registers core))))
    (multiple-value-bind (high low)
        (split-word (cpu/register:get-value register))
      (declare (ignore high))
      (cpu/mmu:write-address (cpu/core:memory core) memory :video low))))

(defmethod cpu/core:execute ((core cpu/core:cpu) (op (eql :vstorei)) arg1 arg2 arg3)
  "vstorei <r_src>, <r_addr> -- Writes lower 8 bits of r_src to :video RAM at address in r_addr"
  (declare (ignore op))
  (declare (ignore arg3))
  (check-type arg1 (integer 0 15))
  (check-type arg2 (integer 0 15))

  (let ((r1 (nth arg1 (cpu/core:registers core)))
        (r2 (cpu/register:get-value (nth arg2 (cpu/core:registers core)))))
    (multiple-value-bind (high low)
        (split-word (cpu/register:get-value r1))
      (declare (ignore high))
      (cpu/mmu:write-address (cpu/core:memory core) r2 :video low))))

(defmethod cpu/core:execute ((core cpu/core:cpu) (op (eql :clrscr)) arg1 arg2 arg3)
  "clrscr -- Fills :video RAM (#x000..#x7FF) with ASCII space (#x20)"
  (declare (ignore op))
  (declare (ignore arg1))
  (declare (ignore arg2))
  (declare (ignore arg3))

  (loop :for x :from cpu/mmu:*video-start* :to cpu/mmu:*video-end*
        :do (cpu/mmu:write-address (cpu/core:memory core) x :video #x20)))

(defmethod cpu/core:execute ((core cpu/core:cpu) (op (eql :jmp)) arg1 arg2 arg3)
  "jmp <label> -- Unconditional jump (PC = join-word(arg1, arg2))"
  (declare (ignore op))
  (declare (ignore arg3))
  (check-type arg1 (unsigned-byte 8))
  (check-type arg2 (unsigned-byte 8))

  (setf (cpu/core:pc core) (join-word arg1 arg2)))

(defmethod cpu/core:execute ((core cpu/core:cpu) (op (eql :jeq)) arg1 arg2 arg3)
  "jeq <label> -- Jump to label if Z = 1 (arg1=hi, arg2=lo)"
  (declare (ignore op))
  (declare (ignore arg3))
  (check-type arg1 (unsigned-byte 8))
  (check-type arg2 (unsigned-byte 8))

  (when (cpu/core:zero core)
    (setf (cpu/core:pc core) (join-word arg1 arg2))))

(defmethod cpu/core:execute ((core cpu/core:cpu) (op (eql :jneq)) arg1 arg2 arg3)
  "jneq <label> -- Jump to label if Z = 0 (arg1=hi, arg2=lo)"
  (declare (ignore op))
  (declare (ignore arg3))
  (check-type arg1 (unsigned-byte 8))
  (check-type arg2 (unsigned-byte 8))

  (unless (cpu/core:zero core)
    (setf (cpu/core:pc core) (join-word arg1 arg2))))

(defmethod cpu/core:execute ((core cpu/core:cpu) (op (eql :jgt)) arg1 arg2 arg3)
  "jgt <label> -- Jump to label if Z = 0 and C = 1 (arg1=hi, arg2=lo)"
  (declare (ignore op))
  (declare (ignore arg3))
  (check-type arg1 (unsigned-byte 8))
  (check-type arg2 (unsigned-byte 8))

  ;; Remember if Z = 0 we have to `NOT` it to ensure `and` works
  (when (and (%unsigned-gte-p core) (not (cpu/core:zero core)))
    (setf (cpu/core:pc core) (join-word arg1 arg2))))

(defmethod cpu/core:execute ((core cpu/core:cpu) (op (eql :jlt)) arg1 arg2 arg3)
  "jlt <label> -- Jump to label if Z = 0 and C = 0"
  (declare (ignore op))
  (declare (ignore arg3))
  (check-type arg1 (unsigned-byte 8))
  (check-type arg2 (unsigned-byte 8))

  ;; Strictly speaking checking zero isn't required but it is more explicit
  (unless (or (%unsigned-gte-p core) (cpu/core:zero core))
    (setf (cpu/core:pc core) (join-word arg1 arg2))))

(defmethod cpu/core:execute ((core cpu/core:cpu) (op (eql :jgte)) arg1 arg2 arg3)
  "jgte <label> -- Jump to label if C = 1"
  (declare (ignore op))
  (declare (ignore arg3))
  (check-type arg1 (unsigned-byte 8))
  (check-type arg2 (unsigned-byte 8))

  (when (%unsigned-gte-p core)
    (setf (cpu/core:pc core) (join-word arg1 arg2))))

(defmethod cpu/core:execute ((core cpu/core:cpu) (op (eql :jlte)) arg1 arg2 arg3)
  "jlte <label> -- Jump to label if C = 0 or Z = 1"
  (declare (ignore op))
  (declare (ignore arg3))
  (check-type arg1 (unsigned-byte 8))
  (check-type arg2 (unsigned-byte 8))

  (when (or (not (%unsigned-gte-p core)) (cpu/core:zero core))
    (setf (cpu/core:pc core) (join-word arg1 arg2))))

(defmethod cpu/core:execute ((core cpu/core:cpu) (op (eql :jsgt)) arg1 arg2 arg3)
  "jsgt <label> -- Jump to label if signed r1 > r2 (Z = 0 and N = V; arg1=hi, arg2=lo)"
  (declare (ignore op))
  (declare (ignore arg3))
  (check-type arg1 (unsigned-byte 8))
  (check-type arg2 (unsigned-byte 8))

  ;; Remember if Z = 0 we have to `NOT` it to ensure `and` works
  (when (and (%signed-gte-p core) (not (cpu/core:zero core)))
    (setf (cpu/core:pc core) (join-word arg1 arg2))))

(defmethod cpu/core:execute ((core cpu/core:cpu) (op (eql :jslt)) arg1 arg2 arg3)
  "jslt <label> -- Jump to label if signed r1 < r2 (Z = 0 and N != V; arg1=hi, arg2=lo)"
  (declare (ignore op))
  (declare (ignore arg3))
  (check-type arg1 (unsigned-byte 8))
  (check-type arg2 (unsigned-byte 8))

  ;; Strictly speaking checking zero isn't required but it is more explicit
  (unless (or (%signed-gte-p core) (cpu/core:zero core))
    (setf (cpu/core:pc core) (join-word arg1 arg2))))

(defmethod cpu/core:execute ((core cpu/core:cpu) (op (eql :jsgte)) arg1 arg2 arg3)
  "jsgte <label> -- Jump to label if signed r1 >= r2 (N = V; arg1=hi, arg2=lo)"
  (declare (ignore op))
  (declare (ignore arg3))
  (check-type arg1 (unsigned-byte 8))
  (check-type arg2 (unsigned-byte 8))

  (when (%signed-gte-p core)
    (setf (cpu/core:pc core) (join-word arg1 arg2))))

(defmethod cpu/core:execute ((core cpu/core:cpu) (op (eql :jslte)) arg1 arg2 arg3)
  "jslte <label> -- Jump to label if signed r1 <= r2 (N != V or Z = 1; arg1=hi, arg2=lo)"
  (declare (ignore op))
  (declare (ignore arg3))
  (check-type arg1 (unsigned-byte 8))
  (check-type arg2 (unsigned-byte 8))

  (when (or (not (%signed-gte-p core)) (cpu/core:zero core))
    (setf (cpu/core:pc core) (join-word arg1 arg2))))

(defmethod cpu/core:execute ((core cpu/core:cpu) (op (eql :call)) arg1 arg2 arg3)
  "call <label> -- Pushes PC onto :stack and jumps to label (arg1=hi, arg2=lo)"
  (declare (ignore op arg3))
  (check-type arg1 (unsigned-byte 8))
  (check-type arg1 (unsigned-byte 8))

  (%push-word core (cpu/core:pc core))
  (setf (cpu/core:pc core) (join-word arg1 arg2)))

(defmethod cpu/core:execute ((core cpu/core:cpu) (op (eql :ret)) arg1 arg2 arg3)
  "ret -- Pops return address from :stack into PC"
  (declare (ignore op arg1 arg2 arg3))

  (setf (cpu/core:pc core) (%pop-word core)))

(defmethod cpu/core:execute ((core cpu/core:cpu) (op (eql :push)) arg1 arg2 arg3)
  "push <r_src> -- Pushes 16-bit value of r_src onto :stack (SP += 2)"
  (declare (ignore op arg2 arg3))
  (check-type arg1 (integer 0 15))

  (%push-word core (cpu/register:get-value (nth arg1 (cpu/core:registers core)))))

(defmethod cpu/core:execute ((core cpu/core:cpu) (op (eql :pop)) arg1 arg2 arg3)
  "pop <r_dst> -- Pops 16-bit word from :stack into r_dst (SP -= 2)"
  (declare (ignore op arg2 arg3))
  (check-type arg1 (integer 0 15))

  (cpu/register:set-value (nth arg1 (cpu/core:registers core)) (%pop-word core)))

(defmethod cpu/core:execute ((core cpu/core:cpu) (op (eql :copy)) arg1 arg2 arg3)
  "cp <r_src>, <r_dst> -- Copies 16-bit value from r_src into r_dst (r_src unchanged)"
  (declare (ignore op arg3))
  (check-type arg1 (integer 0 15))
  (check-type arg2 (integer 0 15))

  (let ((src (nth arg1 (cpu/core:registers core)))
        (dest (nth arg2 (cpu/core:registers core))))
    (cpu/register:set-value dest (cpu/register:get-value src))))

(defmethod cpu/core:execute ((core cpu/core:cpu) (op (eql :loadbi)) arg1 arg2 arg3)
  "loadbi <r_addr>, <r_dest>"
  (declare (ignore op arg3))
  (check-type arg1 (integer 0 15))
  (check-type arg2 (integer 0 15))

  (let* ((addr (cpu/register:get-value (nth arg1 (cpu/core:registers core))))
         (val (cpu/mmu:read-address (cpu/core:memory core) addr :user))
         (dest (nth arg2 (cpu/core:registers core))))
    (setf (cpu/core:zero core) (if (zerop val) 1 0))
    (cpu/register:set-value dest val)))

(defmethod cpu/core:execute ((core cpu/core:cpu) (op (eql :lea)) arg1 arg2 arg3)
  "lea <r_addr>, <r_dest> -- Loads a 16 bit address into the destination register"
  (declare (ignore op))

  (cpu/core:execute core :loadi arg1 arg2 arg3))

(defmethod cpu/core:execute ((core cpu/core:cpu) (op (eql :swap)) arg1 arg2 arg3)
  "swap <r_src>, <r_dest> -- Swaps two registers"
  (declare (ignore op arg3))
  (check-type arg1 (integer 0 15))
  (check-type arg2 (integer 0 15))

  (let* ((reg1 (nth arg1 (cpu/core:registers core)))
         (reg2 (nth arg2 (cpu/core:registers core)))
         (val1 (cpu/register:get-value reg1))
         (val2 (cpu/register:get-value reg2)))
    (cpu/register:set-value reg1 val2)
    (cpu/register:set-value reg2 val1)))

(defmethod cpu/core:execute ((core cpu/core:cpu) (op (eql :jo)) arg1 arg2 arg3)
  "jo <label> -- Jumps if O = 1"
  (declare (ignore op arg3))
  (check-type arg1 (unsigned-byte 8))
  (check-type arg2 (unsigned-byte 8))

  (when (cpu/core:overflow core)
    (setf (cpu/core:pc core) (join-word arg1 arg2))))

(defmethod cpu/core:execute ((core cpu/core:cpu) (op (eql :jno)) arg1 arg2 arg3)
  "jno <label> -- Jumps if O != 1"
  (declare (ignore op arg3))
  (check-type arg1 (unsigned-byte 8))
  (check-type arg2 (unsigned-byte 8))

  (when (not (cpu/core:overflow core))
    (setf (cpu/core:pc core) (join-word arg1 arg2))))

(defmethod cpu/core:execute ((core cpu/core:cpu) (op (eql :jc)) arg1 arg2 arg3)
  "jc <label> -- Jumps if C = 1"
  (declare (ignore op arg3))
  (check-type arg1 (unsigned-byte 8))
  (check-type arg2 (unsigned-byte 8))

  (when (cpu/core:carry core)
    (setf (cpu/core:pc core) (join-word arg1 arg2))))

(defmethod cpu/core:execute ((core cpu/core:cpu) (op (eql :jnc)) arg1 arg2 arg3)
  "jnc <label> -- Jumps if C != 1"
  (declare (ignore op arg3))
  (check-type arg1 (unsigned-byte 8))
  (check-type arg2 (unsigned-byte 8))

  (when (not (cpu/core:carry core))
    (setf (cpu/core:pc core) (join-word arg1 arg2))))

(defmethod cpu/core:execute ((core cpu/core:cpu) op arg1 arg2 arg3)
  (declare (ignore arg1))
  (declare (ignore arg2))
  (declare (ignore arg3))
  (setf (cpu/core:halt core) 1)
  (error 'illegal-instruction-error :instruction op))
