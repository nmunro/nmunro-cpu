(uiop:define-package cpu/register
  (:use #:cl)
  (:export #:register
           #:make-register
           #:make-registers
           #:set-value
           #:get-value
           #:width))

(in-package #:cpu/register)

(defclass register ()
  ((name  :initarg  :name  :initform (error "Must provide a name") :reader   name)
   (width :initarg  :width :initform #xFFFF                        :reader   width)
   (value :initarg  :value :initform 0                             :accessor value)))

(defmethod print-object ((reg register) stream)
  (print-unreadable-object (reg stream)
    (format stream "~A: ~5,'0D" (name reg) (value reg))))

(defun make-register (num)
  (make-instance 'register :name (format nil "r~A" num)))

(defun make-registers (num)
  (loop :for x :from 0 :to (1- num) :collect (make-register x)))

(defun set-value (register value)
  (check-type value (or (signed-byte 16) (unsigned-byte 16)))
  (setf (value register) value))

(defun get-value (register)
  (logand (value register) (width register)))
