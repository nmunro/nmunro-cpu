(uiop:define-package cpu/instruction-set
  (:use #:cl)
  (:shadow #:load)
  (:export #:lookup
           #:halt-condition
           #:illegal-instruction-error
           #:pc))

(in-package #:cpu/instruction-set)

(define-condition illegal-instruction-error (error)
  ((instruction :initarg :instruction :initform nil :reader instruction))
  (:report (lambda (c stream)
             (declare (ignore c))
             (format stream "Ilegal instruction"))))

(defparameter *operators*
  (list
    :halt
    :load
    :store
    :vload
    :vstore
    :sload
    :sstore

    ;; alu operators
    :add
    :sub
    :mul
    :div))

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
  (let* ((memory (logior (ash arg2 4) arg3))
         (register (nth arg1 (cpu/core:registers core)))
         (high (cpu/mmu:read-address memory :user))
         (low (cpu/mmu:read-address (1+ memory) :user)))
    (cpu/register:set-value register (logior (ash high 8) low))))

(defmethod cpu/core:execute ((core cpu/core:cpu) (op (eql :store)) arg1 arg2 arg3)
  "Saves from a register into 2 bytes of memory: store r0, [offset:cell]"
  (declare (ignore op))
  (check-type arg1 (integer 0 15))
  (let* ((memory (logior (ash arg2 4) arg3))
         (register (nth arg1 (cpu/core:registers core))))
    (multiple-value-bind (high low)
        (cpu/utils:split-word (cpu/register:get-value register))
      (cpu/mmu:write-address memory :user high)
      (cpu/mmu:write-address (1+ memory) :user low))))

(defmethod cpu/core:execute ((core cpu/core:cpu) op arg1 arg2 arg3)
  (declare (ignore arg1))
  (declare (ignore arg2))
  (declare (ignore arg3))
  (setf (cpu/core:halt core) 1)
  (error 'illegal-instruction-error :instruction op))
