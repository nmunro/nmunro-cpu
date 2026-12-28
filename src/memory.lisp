(uiop:define-package cpu/memory
  (:use #:cl)
  (:export #:display-memory
           #:read-memory
           #:write-memory
           #:memory-size))

(in-package #:cpu/memory)

(defparameter *memory* (make-array '(256 16) :initial-element #x0))
(defparameter *header* '("Offset" "0" "1" "2" "3" "4" "5" "6" "7" "8" "9" "A" "B" "C" "D" "E" "F"))

(defun memory-size ()
  (array-total-size *memory*))

(defun %memory-location (addr)
  (check-type addr (integer 0 #xFFF))
  (let ((high (ash addr -4))
        (low (logand addr #xF)))
    (list high low)))

(defun read-memory (addr)
  (let ((coords (%memory-location addr)))
    (aref *memory* (car coords) (cadr coords))))

(defun write-memory (addr value)
  (check-type value (integer 0 #xFF))
  (let ((coords (%memory-location addr)))
    (setf (aref *memory* (car coords) (cadr coords)) value)))
