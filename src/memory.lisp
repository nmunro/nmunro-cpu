(uiop:define-package cpu/memory
  (:use #:cl)
  (:export #:read-memory
           #:write-memory
           #:make-memory
           #:headers
           #:memory
           #:size))

(in-package #:cpu/memory)

(defclass memory ()
  ((headers :initarg :headers :initform (list "Offset" "0" "1" "2" "3" "4" "5" "6" "7" "8" "9" "A" "B" "C" "D" "E" "F") :reader headers)
   (memory  :initarg :memory  :initform (make-array '(256 16) :initial-element #x0) :reader memory))
  (:documentation ""))

(defun make-memory ()
  (make-instance 'memory))

(defgeneric size (memory)
  (:documentation "Return the total size of the memory")
  (:method ((memory memory))
    (array-total-size (memory memory))))

(defun %memory-location (addr)
  (let ((high (ash addr -4))
        (low (logand addr #xF)))
    (list high low)))

(defgeneric read-memory (memory addr)
  (:documentation "Reads the memory at addr")
  (:method ((memory memory) (addr integer))
    (check-type addr (integer 0 #xFFF))

    (let ((coords (%memory-location addr)))
      (aref (memory memory) (car coords) (cadr coords)))))

(defgeneric write-memory (memory addr value)
  (:documentation "Writes the value into memory at addr")
  (:method ((memory memory) (addr integer) (value integer))
    (check-type addr (integer 0 #xFFF))
    (check-type value (integer 0 #xFF))

    (let ((coords (%memory-location addr)))
      (setf (aref (memory memory) (car coords) (cadr coords)) value))))
