(uiop:define-package cpu/memory
  (:use #:cl)
  (:export #:display-memory
           #:read-memory
           #:write-memory
           #:draw-memory-grid
           #:memory-size
           #:init-video))

(in-package #:cpu/memory)

(defparameter *memory* (make-array '(256 16) :initial-element "00"))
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
          (push (format nil "~2,'0D" (aref *memory* x y)) data))
        (ascii-table:add-row tbl (cons (cpu/utils:display-hex x) (reverse data)))))
    (ascii-table:display tbl)))

(defun %divisible-by-16-p (num)
  (and (zerop (rem num 16)) (/= num 0)))

(defun %memory-location (offset cell)
  `(,(parse-integer offset :radix 16) ,(parse-integer cell :radix 16)))

(defun %read-memory (offset cell)
  (let ((coords (%memory-location offset cell)))
    (cpu/utils:decode-byte (aref *memory* (car coords) (cadr coords)))))

(defun read-memory (offset cell &key (count 1))
  (when (= 1 count)
    (return-from read-memory (%read-memory offset cell)))

  (let ((data nil))
    (dotimes (x count)
      (let ((value (%read-memory offset cell)))
        (if (string= cell "F")
          (progn
            (setf cell "0")
            (setf offset (cpu/utils:next-hex offset)))
          (setf cell (cpu/utils:next-hex cell)))
        (push value data)))
    (reverse data)))

(defun %write-memory (offset cell value)
  (let ((coords (%memory-location offset cell)))
    (if (characterp value)
        (setf (aref *memory* (car coords) (cadr coords)) (cpu/utils:encode-byte value))
        (setf (aref *memory* (car coords) (cadr coords)) (cpu/utils:encode-byte (character value))))))

(defun write-memory (offset cell value)
  (if (= 1 (length value))
      (%write-memory offset cell value)

    (dotimes (x (length value))
      (let ((o offset)
            (c cell))
        (if (string= cell "F")
          (progn
            (setf cell "0")
            (setf offset (cpu/utils:next-hex offset)))
          (setf cell (cpu/utils:next-hex cell)))
        (%write-memory o c (char value x))))))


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
