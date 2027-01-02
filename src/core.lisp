(uiop:define-package cpu/core
  (:use #:cl)
  (:export #:cpu
           #:pc
           #:sp
           #:zero
           #:carry
           #:overflow
           #:negative
           #:halt
           #:decode
           #:execute
           #:status
           #:registers
           #:run
           #:memory
           #:register-width))

(in-package #:cpu/core)

(defparameter *zero-flag* 0)
(defparameter *carry-flag* 1)
(defparameter *overflow-flag* 2)
(defparameter *negative-flag* 3)
(defparameter *irq-flag* 4)
(defparameter *halt-flag* 5)

(defclass cpu ()
  ((registers       :initarg :registers :initform (error "Must provide registers") :reader registers)
   (program-counter :initarg :pc        :initform 0                                :accessor pc)
   (stack-pointer   :initarg :sp        :initform 0                                :accessor sp)
   (status          :initarg :status    :initform #b0000000000000000               :accessor status)
   (memory          :initarg :memory    :initform (error "Must provide memory")    :reader memory))
  (:documentation "A core provides a way to dispatch execute methods on specialist modules"))

(defgeneric register-width (cpu)
  (:documentation "Get the register width")
  (:method ((core cpu))
    (cpu/register:width (first (registers core)))))

(defgeneric zero (cpu)
  (:documentation "Get's the zero flag from the status register")
  (:method ((core cpu))
    (logbitp *zero-flag* (status core))))

(defgeneric (setf zero) (value cpu)
  (:documentation "Sets the zero flag in the status register")
  (:method (value (core cpu))
    (check-type value (integer 0 1))
    (setf (ldb (byte 1 *zero-flag*) (status core)) value)))

(defgeneric carry (cpu)
  (:documentation "Get's the carry flag from the status register")
  (:method ((core cpu))
    (logbitp *carry-flag* (status core))))

(defgeneric (setf carry) (value cpu)
  (:documentation "Sets the carry flag in the status register")
  (:method (value (core cpu))
    (check-type value (integer 0 1))
    (setf (ldb (byte 1 *carry-flag*) (status core)) value)))

(defgeneric overflow (cpu)
  (:documentation "Get's the overflow flag from the status register")
  (:method ((core cpu))
    (logbitp *overflow-flag* (status core))))

(defgeneric (setf overflow) (value cpu)
  (:documentation "Sets the overflow flag in the status register")
  (:method (value (core cpu))
    (check-type value (integer 0 1))
    (setf (ldb (byte 1 *overflow-flag*) (status core)) value)))

(defgeneric negative (cpu)
  (:documentation "Get's the negative flag from the status register")
  (:method ((core cpu))
    (logbitp *negative-flag* (status core))))

(defgeneric (setf negative) (value cpu)
  (:documentation "Sets the negative flag in the status register")
  (:method (value (core cpu))
    (check-type value (integer 0 1))
    (setf (ldb (byte 1 *negative-flag*) (status core)) value)))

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
    (values (cpu/mmu:read-address (memory core) (pc core) :user)
            (cpu/mmu:read-address (memory core) (+ (pc core) 1) :user)
            (cpu/mmu:read-address (memory core) (+ (pc core) 2) :user)
            (cpu/mmu:read-address (memory core) (+ (pc core) 3) :user))))

(defgeneric decode (core operator)
  (:documentation "Decodes the next instruction"))

(defgeneric update-pc (core)
  (:documentation "Updates the program counter")
  (:method ((core cpu))
    (setf (pc core) (+ (pc core) 4))))

(defgeneric execute (core op arg1 arg2 arg3)
  (:documentation "Executes the instruction"))

(defgeneric run (cpu)
  (:documentation "Runs the cpu loop")
  (:method ((core cpu))
    (multiple-value-bind (operator arg1 arg2 arg3)
        (fetch core)
      (let ((operator (decode core operator)))
        (update-pc core)
        (execute core operator arg1 arg2 arg3)))))
