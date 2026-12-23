(uiop:define-package cpu/memory
  (:use #:cl)
  (:export #:display-memory
           #:read-memory
           #:write-memory
           #:memory-size))

(in-package #:cpu/memory)

(defparameter *memory* (make-array '(256 16) :initial-element #x0))
(defparameter *header* '("Offset" "0" "1" "2" "3" "4" "5" "6" "7" "8" "9" "A" "B" "C" "D" "E" "F"))

;; Display memory is the first 2048 bytes
;; Stack is the next 1024 bytes (cpu stack pointer points to top of stack)
;; Remaining memory for user use starting at 3072

(defun memory-size ()
  (array-total-size *memory*))

(defun display-memory ()
  (let ((tbl (ascii-table:make-table *header* :header (format nil "Memory: ~A bytes" (memory-size)))))
    (dotimes (x (array-dimension *memory* 0))
      (let ((data '()))
        (dotimes (y (array-dimension *memory* 1))
          (push (format nil "~2,'0X" (aref *memory* x y)) data))
        (ascii-table:add-row tbl (cons (cpu/utils:display-hex x) (reverse data)))))
    (ascii-table:display tbl)))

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

;; (display-memory)
;; (write-memory "FF" "0" #\K)
;; (write-memory "FF" "1" #\a)
;; (write-memory "FF" "2" #\r)
;; (write-memory "FF" "3" #\l)
;; (write-memory "FF" "4" #\a)
;; (display-memory)
;; (write-memory "FE" "D" #\$)
;; (write-memory "FE" "E" #\%)
;; (write-memory "FE" "F" #\£)
;; (write-memory "FF" "0" #\#)
;; (write-memory "FF" "1" #\*)
;; (read-memory "FF" "2")
;; (display-memory)
;; (format t "Test: ~S~%" (read-memory "FE" "D" :count 5))

;; (format t "Your name: ~A~%" (read-memory "FF" "0" :count 5))

;; (display-memory)
;; (write-memory #xFF0 #x1D)
;; (read-memory #xFF0)
