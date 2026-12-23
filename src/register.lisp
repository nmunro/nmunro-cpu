(uiop:define-package cpu/register
  (:use #:cl)
  (:export #:register
           #:make-register
           #:make-registers
           #:set-value
           #:get-value))

(in-package #:cpu/register)


(defclass cpu-register ()
  ((name  :initarg  :name  :initform (error "Must provide a name") :reader   name)
   (value :initarg  :value :initform "0"                           :accessor value)))

(defmethod print-object ((reg cpu-register) stream)
  (print-unreadable-object (reg stream)
    (format stream "~A: ~A" (name reg) (value reg))))

(defun make-register (num)
  (make-instance 'cpu-register :name (format nil "r~A" num)))

(defun make-registers (num)
  (loop :for x :from 0 :to (1- num) :collect (make-register x)))

(defun set-value (register value)
  (setf (value register) value))

(defun get-value (register)
  (value register))
