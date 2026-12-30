(uiop:define-package cpu/mmu
  (:use #:cl)
  (:export #:read-address
           #:write-address
           #:memory-out-of-bounds-error))

(in-package #:cpu/mmu)

(define-condition memory-out-of-bounds-error (error)
  ((mode :initarg :mode :reader mode))
  (:report (lambda (c stream)
             (declare (ignore c))
             (format stream "Memory Out Of Bounds"))))

(defun memory-mode (addr)
  (check-type addr integer)

  (typecase addr
    ((integer #x000 #x7FF) :video)
    ((integer #x800 #xBFF) :stack)
    ((integer #xC00 #xFFF) :user)
    (t (error 'memory-out-of-bounds-error))))

(defun read-address (memory addr address-mode)
  (let ((mode (memory-mode addr)))
    (unless (eql mode address-mode)
      (error 'memory-out-of-bounds-error :mode mode))

    (cpu/memory:read-memory memory addr)))

(defun write-address (memory addr address-mode value)
  (let ((mode (memory-mode addr)))
    (unless (eql mode address-mode)
      (error 'memory-out-of-bounds-error :mode mode))

    (cpu/memory:write-memory memory addr value)))
