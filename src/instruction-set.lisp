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

(defparameter *operators*
  (list
    :halt
    :load
    :store
    :loadi ; load immediate

    ;; video
    :vload
    :vstore
    :clrscr

    ;; stack operators
    :sload
    :sstore

    ; control flow
    :jmp
    :jeq
    :jneq
    :jz
    :call
    :ret

    ;; alu operators
    :add
    :sub
    :mul
    :div
    :mod
    :sdiv
    :smod

    ; logical operators
    :and
    :or
    :not
    :neg
    :xor
    :eq
    :neq
    :gt
    :sgt
    :gte
    :sgte
    :lt
    :slt
    :lte
    :slte

    ; shifter
    :ash
    :lsh))

(defmethod cpu/core:decode ((core cpu/core:cpu) (operator integer))
  (declare (ignore core))
  (nth operator *operators*))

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

(defmethod cpu/core:execute ((core cpu/core:cpu) (op (eql :clrscr)) arg1 arg2 arg3)
  "Clears the screen"
  (declare (ignore op))
  (declare (ignore arg1))
  (declare (ignore arg2))
  (declare (ignore arg3))

  (loop :for x :from cpu/mmu:*video-start* :to cpu/mmu:*video-end* :do (cpu/mmu:write-address (cpu/core:memory core) x :video #x20)))

(defmethod cpu/core:execute ((core cpu/core:cpu) op arg1 arg2 arg3)
  (declare (ignore arg1))
  (declare (ignore arg2))
  (declare (ignore arg3))
  (setf (cpu/core:halt core) 1)
  (error 'illegal-instruction-error :instruction op))
