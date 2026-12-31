(uiop:define-package cpu/mmu
  (:use #:cl)
  (:export #:*video-start*
           #:*video-end*
           #:*stack-start*
           #:*stack-end*
           #:*user-start*
           #:*user-end*
           #:read-address
           #:write-address
           #:memory-out-of-bounds-error))

(in-package #:cpu/mmu)

(defparameter *video-start* #x000)
(defparameter *video-end*   #x7FF)
(defparameter *stack-start* #x800)
(defparameter *stack-end*   #xBFF)
(defparameter *user-start*  #xC00)
(defparameter *user-end*    #xFFF)

(define-condition memory-out-of-bounds-error (error)
  ((mode :initarg :mode :reader mode))
  (:report (lambda (c stream)
             (declare (ignore c))
             (format stream "Memory Out Of Bounds"))))

(defun memory-mode (addr)
  (check-type addr integer)

  (cond
    ((<= *video-start* addr *video-end*) :video)
    ((<= *stack-start* addr *stack-end*) :stack)
    ((<= *user-start* addr *user-end*)   :user)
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
