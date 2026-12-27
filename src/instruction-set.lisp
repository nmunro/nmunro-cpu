(uiop:define-package cpu/instruction-set
  (:use #:cl)
  (:shadow #:load)
  (:export #:lookup
           #:halt-condition
           #:illegal-instruction-error
           #:pc))

(in-package #:cpu/instruction-set)

(define-condition halt-condition (error)
  ((pc :initarg :pc :initform #xC00 :reader pc))
  (:report (lambda (c stream)
             (declare (ignore c))
             (format stream "Halting"))))

(define-condition illegal-instruction-error (error)
  ((instruction :initarg :instruction :initform nil :reader instruction))
  (:report (lambda (c stream)
             (declare (ignore c))
             (format stream "Ilegal instruction"))))

(defun halt (arg1 arg2 arg3)
  "Halts the cpu"
  (error 'halt-condition))

(defun load (arg1 arg2 arg3)
  "Saves from memory into a register")

(defun store (arg1 arg2 arg3)
  "Saves from a register into memory")

(defun add (arg1 arg2 arg3)
  "Adds the data in two registers")

(defun sub (arg1 arg2 arg3)
  "Subtracts the data in two registers")

(defun mul (arg1 arg2 arg3)
  "Multiplies the data in two registers")

(defun div (arg1 arg2 arg3)
  "Divides the data in two registers, the lower byte stores the quotient, the higher byte the remainer")

(defun lookup (instruction)
  (getf (list
          48  #'halt
          49  #'load
          50  #'store
          51  #'add
          52  #'sub
          53  #'mul
          54  #'div)
        instruction))
