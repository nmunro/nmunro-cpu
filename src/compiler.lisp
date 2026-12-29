(uiop:define-package cpu/compiler
  (:use #:cl)
  (:export #:process))

(in-package #:cpu/compiler)

(defparameter *white-space* (list #\Newline #\Space #\Tab))

(define-condition illegal-register-error (error)
  ((register :initarg :register :initform nil :reader register)
   (msg :initarg :msg :initform "" :reader msg))
  (:report (lambda (c stream)
             (format stream "Ilegal register: ~A" (msg c)))))

(define-condition illegal-memory-address-error (error)
  ((address :initarg :address :initform nil :reader address)
   (msg :initarg :msg :initform "" :reader msg))
  (:report (lambda (c stream)
             (format stream "Ilegal memory address: ~A" (msg c)))))

(defun format-value (val)
  (format nil "~2,'0X" val))

(defun format-register (reg)
  (check-type reg string)

  (unless (or (= 2 (length reg))
              (= 3 (length reg)))
    (error 'illegal-register-error :register reg :msg "Wrong length"))

  (let ((r (parse-integer (subseq reg 1))))
    (when (> (parse-integer (subseq reg 1)) 15)
      (error 'illegal-register-error :register reg :msg "No such register"))

    (format-value r)))

(defun format-memory (val)
  (check-type val string)

  (unless (and (uiop:string-prefix-p "[" val)
               (uiop:string-suffix-p val "]")
               (eql 3 (position ":" val :test #'string=))
               (= 6 (length val)))
      (error 'illegal-memory-address-error :address val :msg "Incorrectly formatted memory"))

  (let ((offset (subseq val 1 3))
        (cell (subseq val 4 5)))
    (format nil "~2,'0X~2,'0X" (parse-integer offset :radix 16) (parse-integer cell :radix 16))))

(defgeneric compile-instruction (operator operands)
  (:documentation "Compiles an instruction"))

(defmethod compile-instruction ((operator (eql :loadi)) operands)
  (let ((op (position operator cpu/instruction-set:*operators*))
        (val (parse-integer (string-trim '(#\Space) (nth 1 operands)) :radix 16)))
    (multiple-value-bind (high low)
        (cpu/utils:split-word val)
      (format nil "~A~A~A~A"
          (format-value op)
          (format-register (string-trim '(#\Space) (nth 0 operands)))
          (format-value high)
          (format-value low)))))

(defmethod compile-instruction ((operator (eql :load)) operands)
  (let ((op (position operator cpu/instruction-set:*operators*)))
    (format nil "~A~A~A"
            (format-value op)
            (format-register (string-trim '(#\Space) (nth 0 operands)))
            (format-memory (string-trim '(#\Space) (nth 1 operands))))))

(defmethod compile-instruction ((operator (eql :store)) operands)
  (let ((op (position operator cpu/instruction-set:*operators*)))
    (format nil "~A~A~A"
            (format-value op)
            (format-register (string-trim '(#\Space) (nth 0 operands)))
            (format-memory (string-trim '(#\Space) (nth 1 operands))))))

(defmethod compile-instruction ((operator (eql :add)) operands)
  (let ((op (position operator cpu/instruction-set:*operators*)))
    (format nil "~A~A~A~A"
            (format-value op)
            (format-register (string-trim '(#\Space) (nth 0 operands)))
            (format-register (string-trim '(#\Space) (nth 1 operands)))
            (format-register (string-trim '(#\Space) (nth 2 operands))))))

(defmethod compile-instruction ((operator (eql :halt)) operands)
  (declare (ignore operands))

  (let ((op (position operator cpu/instruction-set:*operators*)))
    (format nil "~2,'0X000000" op)))

(defun format-operands (operands)
  (string-trim *white-space* operands))

(defun process-operator (operator &optional operands)
  (compile-instruction (intern (string-upcase operator) :keyword) operands))

(defun compile-line (line)
  (if (position #\Space line)
    (let ((operator (subseq line 0 (position #\Space line)))
          (operands (format-operands (subseq line (position #\Space line)))))
      (process-operator operator (mapcar (lambda (x) (string-trim '(#\,) x)) (uiop:split-string operands :max 3 :separator ","))))
    (process-operator line)))

(defun process (program)
  (with-open-file (s (format nil "~A.bin" program) :direction :output :if-exists :supersede :element-type '(unsigned-byte 8))
    (let* ((lines (uiop:read-file-lines program))
           (data (format nil "~{~A~}" (loop :for line :in lines :collect (compile-line line)))))
      (loop :for i :from 0 :below (length data) :by 2
            :do (write-byte (parse-integer data :start i :end (+ i 2) :radix 16) s)))))

