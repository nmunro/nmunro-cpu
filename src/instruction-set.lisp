(uiop:define-package cpu/instruction-set
  (:use #:cl)
  (:shadow #:load)
  (:export #:*operators*
           #:illegal-instruction-error))

(in-package #:cpu/instruction-set)

(define-condition illegal-instruction-error (error)
  ((instruction :initarg :instruction :initform nil :reader instruction))
  (:report (lambda (c stream)
             (declare (ignore c))
             (format stream "Illegal instruction"))))

(defun %push-word (core word)
  "Push the address in a register into 2 bytes of stack memory, word is the register value"
  (multiple-value-bind (high low)
        (cpu/utils:split-word word)
    (cpu/mmu:write-address (cpu/core:memory core) (cpu/core:sp core) :stack high)
    (cpu/mmu:write-address (cpu/core:memory core) (1+ (cpu/core:sp core)) :stack low)
    (setf (cpu/core:sp core) (+ (cpu/core:sp core) 2))))

(defun %pop-word (core)
  "Pop 2 bytes off the stack and return the joined address to be put in a register"
  (let* ((new-sp (- (cpu/core:sp core) 2))
         (high (cpu/mmu:read-address (cpu/core:memory core) new-sp :stack))
         (low (cpu/mmu:read-address (cpu/core:memory core) (1+ new-sp) :stack)))
    (setf (cpu/core:sp core) new-sp)
    (cpu/utils:join-word high low)))

(defparameter *operators*
  '((:halt . ())
    (:clrscr . ())
    (:load . (:reg :addr))
    (:store . (:reg :addr))
    (:loadi . (:reg :word))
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
    (:lsh . (:reg :byte :reg))))

(defparameter %*operators*
  (list
    :vload   ; @TODO
    :sload  ; @TODO
    :sstore ; @TODO
    :eq  ; @TODO
    :neq ; @TODO
    :gt  ; @TODO
    :sgt ; @TODO
    :gte ; @TODO
    :sgte; @TODO
    :lt  ; @TODO
    :slt ; @TODO
    :lte ; @TODO
    :slte; @TODO
         ))

(defmethod cpu/core:decode ((core cpu/core:cpu) (operator integer))
  (declare (ignore core))
  (car (nth operator *operators*)))

(defmethod cpu/core:execute ((core cpu/core:cpu) (op (eql :halt)) arg1 arg2 arg3)
  "Halts the cpu"
  (declare (ignore op))
  (declare (ignore arg1))
  (declare (ignore arg2))
  (declare (ignore arg3))
  (setf (cpu/core:halt core) 1))

(defmethod cpu/core:execute ((core cpu/core:cpu) (op (eql :load)) arg1 arg2 arg3)
  "Loads 2 bytes from memory into a register: load r, [offset:cell]"
  (declare (ignore op))
  (check-type arg1 (integer 0 15))
  (check-type arg2 (unsigned-byte 8))
  (check-type arg3 (integer 0 15))

  (let* ((memory (logior (ash arg2 4) arg3))
         (register (nth arg1 (cpu/core:registers core)))
         (high (cpu/mmu:read-address (cpu/core:memory core) memory :user))
         (low (cpu/mmu:read-address (cpu/core:memory core) (1+ memory) :user)))
    (cpu/register:set-value register (cpu/utils:join-word high low))))

(defmethod cpu/core:execute ((core cpu/core:cpu) (op (eql :loadi)) arg1 arg2 arg3)
  "Loads a value immediately into a register"
  (declare (ignore op))
  (check-type arg1 (integer 0 15))
  (check-type arg2 (unsigned-byte 8))
  (check-type arg3 (unsigned-byte 8))

  (let* ((register (nth arg1 (cpu/core:registers core)))
         (value (cpu/utils:join-word arg2 arg3)))
    (cpu/register:set-value register value)))

(defmethod cpu/core:execute ((core cpu/core:cpu) (op (eql :store)) arg1 arg2 arg3)
  "Saves from a register into 2 bytes of memory: store r0, [offset:cell]"
  (declare (ignore op))
  (check-type arg1 (integer 0 15))
  (check-type arg2 (unsigned-byte 8))
  (check-type arg3 (integer 0 15))

  (let* ((memory (logior (ash arg2 4) arg3))
         (register (nth arg1 (cpu/core:registers core))))
    (multiple-value-bind (high low)
        (cpu/utils:split-word (cpu/register:get-value register))
      (cpu/mmu:write-address (cpu/core:memory core) memory :user high)
      (cpu/mmu:write-address (cpu/core:memory core) (1+ memory) :user low))))

(defmethod cpu/core:execute ((core cpu/core:cpu) (op (eql :vstore)) arg1 arg2 arg3)
  "Stores the lower 8 bits of a register into the memory address"
  (declare (ignore op))
  (check-type arg1 (integer 0 15))
  (check-type arg2 (unsigned-byte 8))
  (check-type arg3 (integer 0 15))

  (let* ((memory (logior (ash arg2 4) arg3))
         (register (nth arg1 (cpu/core:registers core))))
    (multiple-value-bind (high low)
        (cpu/utils:split-word (cpu/register:get-value register))
      (declare (ignore high))
      (cpu/mmu:write-address (cpu/core:memory core) memory :video low))))

(defmethod cpu/core:execute ((core cpu/core:cpu) (op (eql :vstorei)) arg1 arg2 arg3)
  "Writes the lower 8 bits of register1 into the address stored in register2, can ignore arg3 since a register is 1 byte"
  (declare (ignore op))
  (declare (ignore arg3))
  (check-type arg1 (integer 0 15))
  (check-type arg2 (integer 0 15))

  (let ((r1 (nth arg1 (cpu/core:registers core)))
        (r2 (cpu/register:get-value (nth arg2 (cpu/core:registers core)))))
    (multiple-value-bind (high low)
        (cpu/utils:split-word (cpu/register:get-value r1))
      (declare (ignore high))
      (cpu/mmu:write-address (cpu/core:memory core) r2 :video low))))

(defmethod cpu/core:execute ((core cpu/core:cpu) (op (eql :clrscr)) arg1 arg2 arg3)
  "Clears the screen"
  (declare (ignore op))
  (declare (ignore arg1))
  (declare (ignore arg2))
  (declare (ignore arg3))

  (loop :for x :from cpu/mmu:*video-start* :to cpu/mmu:*video-end*
        :do (cpu/mmu:write-address (cpu/core:memory core) x :video #x20)))

(defmethod cpu/core:execute ((core cpu/core:cpu) (op (eql :jmp)) arg1 arg2 arg3)
  "Unconditional jump"
  (declare (ignore op))
  (declare (ignore arg3))
  (check-type arg1 (unsigned-byte 8))
  (check-type arg2 (unsigned-byte 8))

  (setf (cpu/core:pc core) (cpu/utils:join-word arg1 arg2)))

(defmethod cpu/core:execute ((core cpu/core:cpu) (op (eql :jeq)) arg1 arg2 arg3)
  "Jump if zero"
  (declare (ignore op))
  (declare (ignore arg3))
  (check-type arg1 (unsigned-byte 8))
  (check-type arg2 (unsigned-byte 8))

  (when (cpu/core:zero core)
    (setf (cpu/core:pc core) (cpu/utils:join-word arg1 arg2))))

(defmethod cpu/core:execute ((core cpu/core:cpu) (op (eql :jneq)) arg1 arg2 arg3)
  "Jump if not zero"
  (declare (ignore op))
  (declare (ignore arg3))
  (check-type arg1 (unsigned-byte 8))
  (check-type arg2 (unsigned-byte 8))

  (unless (cpu/core:zero core)
    (setf (cpu/core:pc core) (cpu/utils:join-word arg1 arg2))))

(defmethod cpu/core:execute ((core cpu/core:cpu) (op (eql :call)) arg1 arg2 arg3)
  "Jump to the label and push the current address to the stack"
  (declare (ignore op arg3))
  (check-type arg1 (unsigned-byte 8))
  (check-type arg1 (unsigned-byte 8))

  (%push-word core (cpu/core:pc core))
  (setf (cpu/core:pc core) (cpu/utils:join-word arg1 arg2)))

(defmethod cpu/core:execute ((core cpu/core:cpu) (op (eql :ret)) arg1 arg2 arg3)
  "Return to address popped from the stack"
  (declare (ignore op arg1 arg2 arg3))

  (setf (cpu/core:pc core) (%pop-word core)))

(defmethod cpu/core:execute ((core cpu/core:cpu) (op (eql :push)) arg1 arg2 arg3)
  "Push to the stack"
  (declare (ignore op arg2 arg3))
  (check-type arg1 (integer 0 15))

  (%push-word core (cpu/register:get-value (nth arg1 (cpu/core:registers core)))))


(defmethod cpu/core:execute ((core cpu/core:cpu) (op (eql :pop)) arg1 arg2 arg3)
  "Pop from the stack"
  (declare (ignore op arg2 arg3))
  (check-type arg1 (integer 0 15))

  (cpu/register:set-value (nth arg1 (cpu/core:registers core)) (%pop-word core)))

(defmethod cpu/core:execute ((core cpu/core:cpu) op arg1 arg2 arg3)
  (declare (ignore arg1))
  (declare (ignore arg2))
  (declare (ignore arg3))
  (setf (cpu/core:halt core) 1)
  (error 'illegal-instruction-error :instruction op))
