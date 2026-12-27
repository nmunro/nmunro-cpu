(uiop:define-package cpu/core
  (:use #:cl)
  (:export #:cpu
           #:pc
           #:sp
           #:zero
           #:overflow
           #:halt
           #:status
           #:registers
           #:run))

(in-package #:cpu/core)

(defparameter *zero-flag* 0)
(defparameter *overflow-flag* 1)
(defparameter *halt-flag* 2)

(defclass cpu ()
  ((registers       :initarg :registers :initform (error "Must provide registers") :reader registers)
   (program-counter :initarg :pc        :initform 0                                :accessor pc)
   (stack-pointer   :initarg :sp        :initform 0                                :accessor sp)
   (status          :initarg :status    :initform #b0000000000000000               :accessor status))
  (:documentation "A core provides a way to dispatch execute methods on specialist modules"))

(defgeneric zero (cpu)
  (:documentation "Get's the zero flag from the status register")
  (:method ((core cpu))
    (logbitp *zero-flag* (status core))))

(defgeneric (setf zero) (value cpu)
  (:documentation "Sets the zero flag in the status register")
  (:method (value (core cpu))
    (check-type value (integer 0 1))
    (setf (ldb (byte 1 *zero-flag*) (status core)) value)))

(defgeneric overflow (cpu)
  (:documentation "Get's the overflow flag from the status register")
  (:method ((core cpu))
    (logbitp *overflow-flag* (status core))))

(defgeneric (setf overflow) (value cpu)
  (:documentation "Sets the overflow flag in the status register")
  (:method (value (core cpu))
    (check-type value (integer 0 1))
    (setf (ldb (byte 1 *overflow-flag*) (status core)) value)))

(defgeneric halt (cpu)
  (:documentation "Get's the halt flag from the status register")
  (:method ((core cpu))
    (logbitp *halt-flag* (status core))))

(defgeneric (setf halt) (value cpu)
  (:documentation "Sets the halt flag in the status register")
  (:method (value (core cpu))
    (check-type value (integer 0 1))
    (setf (ldb (byte 1 *halt-flag*) (status core)) value)))

(defgeneric fetch (core)
  (:documentation "Fetches the next instruction")
  (:method ((core cpu))
    (values (cpu/mmu:read-address (pc core) :user)
            (cpu/mmu:read-address (+ (pc core) 1) :user)
            (cpu/mmu:read-address (+ (pc core) 2) :user)
            (cpu/mmu:read-address (+ (pc core) 3) :user))))

(defgeneric decode (core operator arg1 arg2 arg3)
  (:documentation "Decodes the next instruction")
  (:method ((core cpu) operator arg1 arg2 arg3)
    (cpu/instruction-set:lookup operator)))

(defgeneric update-pc (core)
  (:documentation "Updates the program counter")
  (:method ((core cpu))
    (setf (pc core) (+ (pc core) 4))))

(defgeneric execute (core operand arg1 arg2 arg3)
  (:documentation "Executes the instruction")
  (:method ((core cpu) operand arg1 arg2 arg3)
    (funcall operand arg1 arg2 arg3)))

(defgeneric run (cpu)
  (:documentation "Runs the cpu loop")
  (:method ((core cpu))
    (multiple-value-bind (operator arg1 arg2 arg3)
        (fetch core)
      (let ((decoded (decode core operator arg1 arg2 arg3)))
        (update-pc core)
        (execute core decoded arg1 arg2 arg3)))))
