(uiop:define-package cpu/compiler
  (:use #:cl)
  (:import-from #:arrow-macros #:->)
  (:export #:process))

(in-package #:cpu/compiler)

(defparameter *white-space* (list #\Newline #\Space #\Tab))
(defparameter *delimiters* (cons #\, *white-space*))
(defparameter *number-bases* '((#\b . 2) (#\o . 8) (#\d . 10) (#\x . 16)))
(defparameter *labels* nil)

(define-condition illegal-label-error (error)
  ((label :initarg :label :initform nil :reader label))
  (:report (lambda (c stream)
             (format stream "Illegal label: ~A" (label c)))))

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

(define-condition illegal-operand-count-error (error)
  ((operator :initarg :operator :initform nil :reader operator)
   (expected :initarg :expected :initform 0   :reader expected)
   (got      :initarg :got      :initform 0   :reader got))
  (:report (lambda (c stream)
             (format stream "Illegal operand count for ~A: expected ~D, got ~D"
                     (operator c) (expected c) (got c)))))

(define-condition unterminated-string-literal-error (error)
  ((str :initarg :str :initform nil :reader str))
  (:report (lambda (c stream)
             (format stream "Unterminated string literal: ~A" (str c)))))

(defun dc-b-p (line)
  (and (>= (length line) 5)
       (string-equal (subseq line 0 5) "dc.b ")))

(defun parse-register (reg)
  (check-type reg string)

  (unless (and (or (= 2 (length reg)) (= 3 (length reg)))
               (char-equal #\r (char reg 0)))
    (error 'illegal-register-error :register reg))

  (let ((r (parse-integer (subseq reg 1))))
    (unless (<= 0 r 15)
      (error 'illegal-register-error :register reg))

    r))

(defun parse-address (val)
  (check-type val string)

  (unless (and (uiop:string-prefix-p "[" val)
               (uiop:string-suffix-p val "]")
               (eql 3 (position ":" val :test #'string=))
               (= 6 (length val)))
      (error 'illegal-memory-address-error :address val))

  (let ((offset (subseq val 1 3))
        (cell (subseq val 4 5)))
    (list (parse-integer offset :radix 16)
          (parse-integer cell :radix 16))))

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

(defgeneric encode-operand (kind token)
  (:documentation "Encodes the operand for an operator")
  (:method ((kind (eql :reg)) (token string))
    (declare (ignore kind))

    (list (parse-register token)))

  (:method ((kind (eql :addr)) (token string))
    (declare (ignore kind))

    (parse-address token))

  (:method ((kind (eql :byte)) (token string))
    (declare (ignore kind))

    (let ((val (parse-literal token)))
      (unless (typep val '(or (signed-byte 8) (unsigned-byte 8)))
        (error 'illegal-literal-error :value token))

      (list (logand val #xFF))))

  (:method ((kind (eql :word)) (token string))
    (declare (ignore kind))

    (multiple-value-list (cpu/instruction-set:split-word (parse-literal token))))

  (:method ((kind (eql :label)) (token string))
    (declare (ignore kind))

    (let ((addr (gethash (string-upcase token) *labels*)))
      (if (null addr)
        (error 'illegal-label-error :label token))
        (multiple-value-list (cpu/instruction-set:split-word addr)))))

(defun parse-dc-b (args)
  "Accepts args and processed the dc.b"
  (check-type args string)

  (let ((i 0)
        (len (length args))
        (bytes nil))
    (loop :while (< i len)
          :do (cond
                ;; Skip the delimiters
                ((member (char args i) *delimiters*)
                 (incf i))

                ;; Process character in string
                ((char= (char args i) #\")
                 (incf i)
                 (let ((end (position #\" args :start i)))
                   (unless end
                     (error 'unterminated-string-literal-error :str args))

                   (loop :for ch :across (subseq args i end) :do (push (char-code ch) bytes))
                   (setf i (1+ end))))

                ;; Terminating character / byte literal
                (t
                 (let* ((end (or (position-if (lambda (c) (member c *delimiters*)) args :start i) len))
                        (token (subseq args i end)))
                   (push (first (encode-operand :byte token)) bytes)
                   (setf i end)))))

    (nreverse bytes)))

(defun compile-instruction (operator operands)
  "Compiles an instruction into a 4-byte list."
  (let ((entry (assoc operator cpu/instruction-set:*operators*)))
    (unless entry
      (error 'cpu/instruction-set:illegal-instruction-error :instruction operator))

    (let ((spec (cdr entry))
          (op (position operator cpu/instruction-set:*operators* :key #'car)))
      (unless (= (length operands) (length spec))
        (error 'illegal-operand-count-error
               :operator operator
               :expected (length spec)
               :got (length operands)))

      (let ((bytes (cons op (mapcan #'encode-operand spec operands))))
        (assert (<= (length bytes) 4))
        (append bytes (make-list (- 4 (length bytes)) :initial-element 0))))))

(defun format-operands (operands)
  (string-trim *white-space* operands))

(defun process-operator (operator &optional operands)
  (compile-instruction (intern (string-upcase operator) :keyword) operands))

(defun compile-line (line)
  (flet ((trim-whitespace (x) (string-trim *delimiters* x)))
    (cond
      ((dc-b-p line)
       (parse-dc-b (subseq line 5)))

      ((position #\Space line)
        (let ((operator (subseq line 0 (position #\Space line)))
              (operands (format-operands (subseq line (position #\Space line)))))
          (process-operator operator (mapcar #'trim-whitespace (uiop:split-string operands :max 3 :separator ",")))))

      (t
        (process-operator line)))))

(defun filter-lines (lines)
  (remove-if #'uiop:emptyp
    (mapcar (lambda (item)
              (let ((comment (position #\; item)))
                  (string-trim *white-space* (if comment (subseq item 0 comment) item))))
      lines)))

(defun partition-section (lines)
  (let ((section :code)
        (code-section nil)
        (data-section nil))
    (dolist (line lines)
      (cond
        ((string-equal line ".code")
         (setf section :code))

        ((string-equal line ".data")
         (setf section :data))

        ((eql section :code)
         (push line code-section))

        ((eql section :data)
         (push line data-section))))
    (append (nreverse code-section) (nreverse data-section))))

(defun extract-labels (lines)
  (loop :with addr = cpu/mmu:*user-start*
        :for line :in lines
        :if (uiop:string-suffix-p line ":")
          :do (setf (gethash (string-upcase (subseq line 0 (1- (length line)))) *labels*) addr)
        :else :if (dc-b-p line)
          :do (incf addr (length (parse-dc-b (subseq line 5))))
          :and :collect line
        :else
          :do (incf addr 4)
          :and :collect line))

(defun process (program)
  (setf *labels* (make-hash-table :test #'equal))

  (let ((current-line nil))
    (flet ((report-error (c)
             (if current-line
                 (format *error-output* "~&Compile error in ~A on ~S: ~A~%" program current-line c)
                 (format *error-output* "~&Compile error in ~A: ~A~%" program c))))
      (handler-case
          (let* ((lines (-> program uiop:read-file-lines filter-lines partition-section extract-labels))
                 (bytes (loop :for line :in lines :do (setf current-line line) :nconc (compile-line line))))
            (with-open-file (s (make-pathname :type "bin" :defaults program) :direction :output :if-exists :supersede :element-type '(unsigned-byte 8))
              (dolist (byte bytes)
                (write-byte byte s))))

        (illegal-label-error (c)
          (report-error c))

        (illegal-register-error (c)
          (report-error c))

        (illegal-memory-address-error (c)
          (report-error c))

        (illegal-literal-error (c)
          (report-error c))

        (illegal-operand-count-error (c)
          (report-error c))

        (unterminated-string-literal-error (c)
          (report-error c))

        (cpu/instruction-set:illegal-instruction-error (c)
          (report-error c))

        (parse-error (c)
          (report-error c))

        (file-error (c)
          (report-error c))))))
