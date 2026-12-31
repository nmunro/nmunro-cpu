(uiop:define-package cpu/compiler
  (:use #:cl)
  (:export #:process))

(in-package #:cpu/compiler)

(defparameter *white-space* (list #\Newline #\Space #\Tab))
(defparameter *number-bases* '((#\b . 2) (#\o . 8) (#\d . 10) (#\x . 16)))

(define-condition illegal-register-error (error)
  ((register :initarg :register :initform nil :reader register))
  (:report (lambda (c stream)
             (format stream "Illegal register: ~A" (register c)))))

(define-condition illegal-memory-address-error (error)
  ((address :initarg :address :initform nil :reader address))
  (:report (lambda (c stream)
             (format stream "Illegal memory address: ~A" (address c)))))

(define-condition illegal-literal-error (error)
  ((value :initarg :value :initform nil :reader value))
  (:report (lambda (c stream)
             (format stream "Illegal numeric literal: ~A" (value c)))))

(defun format-number (val)
  (format nil "~2,'0X" val))

(defun format-register (reg)
  (check-type reg string)

  (unless (and (or (= 2 (length reg)) (= 3 (length reg)))
               (char-equal #\r (char reg 0)))
    (error 'illegal-register-error :register reg))

  (let ((r (parse-integer (subseq reg 1))))
    (unless (<= 0 r 15)
      (error 'illegal-register-error :register reg))

    (format-number r)))

(defun format-memory (val)
  (check-type val string)

  (unless (and (uiop:string-prefix-p "[" val)
               (uiop:string-suffix-p val "]")
               (eql 3 (position ":" val :test #'string=))
               (= 6 (length val)))
      (error 'illegal-memory-address-error :address val))

  (let ((offset (subseq val 1 3))
        (cell (subseq val 4 5)))
    (format nil "~2,'0X~2,'0X" (parse-integer offset :radix 16) (parse-integer cell :radix 16))))

(defun parse-literal (literal)
  "Parses a literal and converts it into a number"
  (check-type literal string)

  (unless (and (>= (length literal) 3) (char= (char literal 0) #\#))
    (error 'illegal-literal-error :value literal))

  (let ((radix (cdr (assoc (char-downcase (char literal 1)) *number-bases*))))
    (unless radix
      (error 'illegal-literal-error :value literal))

    (let ((val (parse-integer literal :start 2 :radix radix)))
      (unless (typep val '(or (signed-byte 16) (unsigned-byte 16)))
        (error 'illegal-literal-error :value literal))

      val)))

(defun compile-alu-instruction (operator operands)
  (let ((op (position operator cpu/instruction-set:*operators*)))
    (format nil "~A~A~A~A"
            (format-number op)
            (format-register (string-trim '(#\Space) (nth 0 operands)))
            (format-register (string-trim '(#\Space) (nth 1 operands)))
            (format-register (string-trim '(#\Space) (nth 2 operands))))))

(defun compile-load-store-instruction (operator operands)
  (let ((op (position operator cpu/instruction-set:*operators*)))
    (format nil "~A~A~A"
            (format-number op)
            (format-register (string-trim '(#\Space) (nth 0 operands)))
            (format-memory (string-trim '(#\Space) (nth 1 operands))))))

(defun compile-shift-instruction (operator operands)
  (let ((op (position operator cpu/instruction-set:*operators*)))
    (format nil "~A~A~A~A"
            (format-number op)
            (format-register (string-trim '(#\Space) (nth 0 operands)))
            (format-number (logand (parse-literal (string-trim '(#\Space) (nth 1 operands))) #xFF))
            (format-register (string-trim '(#\Space) (nth 2 operands))))))

(defgeneric compile-instruction (operator operands)
  (:documentation "Compiles an instruction"))

(defmethod compile-instruction ((operator (eql :loadi)) operands)
  (let ((op (position operator cpu/instruction-set:*operators*))
        (val (parse-literal (string-trim '(#\Space) (nth 1 operands)))))
    (multiple-value-bind (high low)
        (cpu/utils:split-word val)
      (format nil "~A~A~A~A"
          (format-number op)
          (format-register (string-trim '(#\Space) (nth 0 operands)))
          (format-number high)
          (format-number low)))))

(defmethod compile-instruction ((operator (eql :load)) operands)
  (compile-load-store-instruction operator operands))

(defmethod compile-instruction ((operator (eql :store)) operands)
  (compile-load-store-instruction operator operands))

(defmethod compile-instruction ((operator (eql :vstore)) operands)
  (compile-load-store-instruction operator operands))

(defmethod compile-instruction ((operator (eql :add)) operands)
  (compile-alu-instruction operator operands))

(defmethod compile-instruction ((operator (eql :sub)) operands)
  (compile-alu-instruction operator operands))

(defmethod compile-instruction ((operator (eql :mul)) operands)
  (compile-alu-instruction operator operands))

(defmethod compile-instruction ((operator (eql :div)) operands)
  (compile-alu-instruction operator operands))

(defmethod compile-instruction ((operator (eql :sdiv)) operands)
  (compile-alu-instruction operator operands))

(defmethod compile-instruction ((operator (eql :mod)) operands)
  (compile-alu-instruction operator operands))

(defmethod compile-instruction ((operator (eql :smod)) operands)
  (compile-alu-instruction operator operands))

(defmethod compile-instruction ((operator (eql :clrscr)) operands)
  (declare (ignore operands))

  (let ((op (position operator cpu/instruction-set:*operators*)))
    (format nil "~2,'0X000000" op)))

(defmethod compile-instruction ((operator (eql :ash)) operands)
  (compile-shift-instruction operator operands))

(defmethod compile-instruction ((operator (eql :lsh)) operands)
  (compile-shift-instruction operator operands))

(defmethod compile-instruction ((operator (eql :halt)) operands)
  (declare (ignore operands))

  (let ((op (position operator cpu/instruction-set:*operators*)))
    (format nil "~2,'0X000000" op)))

(defmethod compile-instruction ((operator (eql :not)) operands)
  (let ((op (position operator cpu/instruction-set:*operators*)))
    (format nil "~A~A~A00"
            (format-number op)
            (format-register (string-trim '(#\Space) (nth 0 operands)))
            (format-register (string-trim '(#\Space) (nth 1 operands))))))

(defmethod compile-instruction ((operator (eql :neg)) operands)
  (let ((op (position operator cpu/instruction-set:*operators*)))
    (format nil "~A~A~A00"
            (format-number op)
            (format-register (string-trim '(#\Space) (nth 0 operands)))
            (format-register (string-trim '(#\Space) (nth 1 operands))))))

(defmethod compile-instruction (operator operands)
  (declare (ignore operands))
  (error 'cpu/instruction-set:illegal-instruction-error :instruction operator))

(defun format-operands (operands)
  (string-trim *white-space* operands))

(defun process-operator (operator &optional operands)
  (compile-instruction (intern (string-upcase operator) :keyword) operands))

(defun normalize-line (line)
  ;; @TODO: Need to capture labels, intentation etc, but for now it just passes through
  line)

(defun compile-line (line)
  (if (position #\Space line)
    (let ((operator (subseq line 0 (position #\Space line)))
          (operands (format-operands (subseq line (position #\Space line)))))
      (process-operator operator (mapcar (lambda (x) (string-trim '(#\,) x)) (uiop:split-string operands :max 3 :separator ","))))
    (process-operator line)))

(defun filter-lines (lines)
  (remove-if #'uiop:emptyp
    (mapcar (lambda (item)
              (let ((comment (position #\; item)))
                  (string-trim *white-space* (if comment (subseq item 0 comment) item))))
      lines)))

(defun process (program)
  (with-open-file (s (make-pathname :type "bin" :defaults program) :direction :output :if-exists :supersede :element-type '(unsigned-byte 8))
    (let* ((lines (filter-lines (uiop:read-file-lines program)))
           (data (format nil "~{~A~}" (loop :for line :in lines :collect (compile-line (normalize-line line))))))
      (loop :for i :from 0 :below (length data) :by 2
            :do (write-byte (parse-integer data :start i :end (+ i 2) :radix 16) s)))))
