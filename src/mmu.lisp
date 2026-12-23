(uiop:define-package cpu/mmu
  (:use #:cl)
  (:export #:read-address
           #:write-address))

(in-package #:cpu/mmu)

(defparameter *video-memory* #x000)
(defparameter *stack-memory* #x800)
(defparameter *user-memory* #xC00)

(defun memory-mode (addr)
  (etypecase addr
    ((integer #x0 #x7FF) :video)
    ((integer #x800 #xBFF) :stack)
    ((integer #xC00 #xFFF) :user)))

(defun translate-to-grid (addr)
  (check-type addr (integer 0 4095))
  (let ((mode (memory-mode addr)))
    (multiple-value-bind (q r)
      (floor addr 16)
    (values (list (format nil "~2,'0X" q) (format nil "~1,'0X" r)) mode))))

(defun read-address (addr)
  (let ((addr (translate-to-grid addr)))
    addr))

(defun write-address (addr value)
  (let ((addr (translate-to-grid addr)))
    addr))

(translate-to-grid #x000)
(translate-to-grid #x800)
(translate-to-grid #xC00)
