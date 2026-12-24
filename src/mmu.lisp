(uiop:define-package cpu/mmu
  (:use #:cl)
  (:export #:read-address
           #:write-address))

(in-package #:cpu/mmu)

(define-condition memory-out-of-bounds (error)
  ((mode :initarg :mode :reader mode)))

(defun memory-mode (addr)
  (check-type addr (integer #x000 #xFFF))
  (etypecase addr
    ((integer #x000 #x7FF) :video)
    ((integer #x800 #xBFF) :stack)
    ((integer #xC00 #xFFF) :user)))

(defun read-address (addr address-mode)
  (let ((mode (memory-mode addr)))
    (unless (eql mode address-mode)
      (error 'memory-out-of-bounds :mode mode))

    (cpu/memory:read-memory addr)))

(defun write-address (addr address-mode value)
  (let ((mode (memory-mode addr)))
    (unless (eql mode address-mode)
      (error 'memory-out-of-bounds :mode mode))

    (cpu/memory:write-memory addr value)))
