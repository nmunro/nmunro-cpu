(uiop:define-package cpu/alu
  (:use #:cl)
  (:export #:zero-division-error))

(in-package #:cpu/alu)

(define-condition zero-division-error (error)
  ()
  (:report (lambda (c stream)
             (declare (ignore c))
             (format stream "Division By Zero"))))

(defun %zero-p (num)
  "Returns T if a number is 0"
  (= num 0))

(defun %negative-p (num)
  "Returns T if a number is negative"
  (logbitp 15 num))

(defun %carry-p (num)
  "Returns T if a number carries over"
  (not (zerop (ash num -16))))

(defun %overflow-p (num1 num2 result)
  "Returns T if a number overflows"
  (let ((num1-sign (%negative-p num1)))
    (and (eql num1-sign (%negative-p num2))
         (not (eql num1-sign (%negative-p result))))))

(defun %to-signed (num)
  "Interprets an unsigned 16-bit word as a signed 16-bit integer (-32768..32767)."
  (if (%negative-p num) (- num #x10000) num))

(defun %signed-overflow (num1 num2 &key (fn (error "Must provide an operator")))
  "Returns 1 if the result of operating num1 and num2 doesn't fit in 16 bits else 0"
  (if (not (typep (funcall fn (%to-signed num1) (%to-signed num2)) '(signed-byte 16))) 1 0))

(defun %add (core val1 val2 &key (carry 0))
  "Adder, also performs subtraction via a + (~b) + 1, when (C)arry is set to 1 we did NOT borrow"
  (let* ((res (+ val1 val2 carry))
         (wrapped (logand res #xFFFF)))
    (setf (cpu/core:zero core) (if (%zero-p wrapped) 1 0))
    (setf (cpu/core:negative core) (if (%negative-p wrapped) 1 0))
    (setf (cpu/core:carry core) (if (%carry-p res) 1 0))
    (setf (cpu/core:overflow core) (if (%overflow-p val1 val2 wrapped) 1 0))
    wrapped))

(defun %div (core val1 val2 div-fn &key (signed nil))
  (when (= 0 val2)
      (error 'zero-division-error))

  (let* ((res (funcall div-fn (if signed (%to-signed val1) val1) (if signed (%to-signed val2) val2)))
         (wrapped (logand res #xFFFF)))
      (setf (cpu/core:zero core) (if (%zero-p wrapped) 1 0))
      (setf (cpu/core:negative core) (if (%negative-p wrapped) 1 0))
      (setf (cpu/core:carry core) 0) ;; Will always be zero
      (setf (cpu/core:overflow core) (if signed (%signed-overflow val1 val2 :fn div-fn) 0))
      wrapped))

(defmethod cpu/core:execute ((core cpu/core:cpu) (op (eql :add)) arg1 arg2 arg3)
  "Adds the data in two registers"
  (declare (ignore op))
  (check-type arg1 (integer 0 15))
  (check-type arg2 (integer 0 15))
  (check-type arg3 (integer 0 15))

  (let* ((val1 (cpu/register:get-value (nth arg1 (cpu/core:registers core))))
         (val2 (cpu/register:get-value (nth arg2 (cpu/core:registers core))))
         (reg (nth arg3 (cpu/core:registers core))))
    (cpu/register:set-value reg (%add core val1 val2))))

(defmethod cpu/core:execute ((core cpu/core:cpu) (op (eql :sub)) arg1 arg2 arg3)
  "Subtracts the data in two registers"
  (declare (ignore op))
  (check-type arg1 (integer 0 15))
  (check-type arg2 (integer 0 15))
  (check-type arg3 (integer 0 15))

  (let* ((val1 (cpu/register:get-value (nth arg1 (cpu/core:registers core))))
         (val2 (cpu/register:get-value (nth arg2 (cpu/core:registers core))))
         (reg (nth arg3 (cpu/core:registers core))))
    (cpu/register:set-value reg (%add core val1 (cpu/utils:ones-complement val2) :carry 1))))

(defmethod cpu/core:execute ((core cpu/core:cpu) (op (eql :mul)) arg1 arg2 arg3)
  "Multiplies the data in two registers"
  (declare (ignore op))
  (check-type arg1 (integer 0 15))
  (check-type arg2 (integer 0 15))
  (check-type arg3 (integer 0 15))

  (let* ((val1 (cpu/register:get-value (nth arg1 (cpu/core:registers core))))
         (val2 (cpu/register:get-value (nth arg2 (cpu/core:registers core))))
         (reg (nth arg3 (cpu/core:registers core)))
         (res (* val1 val2))
         (wrapped (logand res #xFFFF)))
    (setf (cpu/core:zero core) (if (%zero-p wrapped) 1 0))
    (setf (cpu/core:negative core) (if (%negative-p wrapped) 1 0))
    (setf (cpu/core:carry core) (if (%carry-p res) 1 0))
    (setf (cpu/core:overflow core) (%signed-overflow val1 val2 :fn #'*))
    (cpu/register:set-value reg wrapped)))

(defmethod cpu/core:execute ((core cpu/core:cpu) (op (eql :div)) arg1 arg2 arg3)
  "Unsigned division arg1 by arg2 and stores the quotient in arg3"
  (declare (ignore op))
  (check-type arg1 (integer 0 15))
  (check-type arg2 (integer 0 15))
  (check-type arg3 (integer 0 15))

  (let* ((val1 (cpu/register:get-value (nth arg1 (cpu/core:registers core))))
         (val2 (cpu/register:get-value (nth arg2 (cpu/core:registers core))))
         (reg (nth arg3 (cpu/core:registers core))))
    (cpu/register:set-value reg (%div core val1 val2 #'floor))))

(defmethod cpu/core:execute ((core cpu/core:cpu) (op (eql :sdiv)) arg1 arg2 arg3)
  "Signed division arg1 by arg2 and stores the quotient in arg3"
  (declare (ignore op))
  (check-type arg1 (integer 0 15))
  (check-type arg2 (integer 0 15))
  (check-type arg3 (integer 0 15))

  (let* ((val1 (cpu/register:get-value (nth arg1 (cpu/core:registers core))))
         (val2 (cpu/register:get-value (nth arg2 (cpu/core:registers core))))
         (reg (nth arg3 (cpu/core:registers core))))
    (cpu/register:set-value reg (%div core val1 val2 #'floor :signed t))))

(defmethod cpu/core:execute ((core cpu/core:cpu) (op (eql :mod)) arg1 arg2 arg3)
  "Unsigned mod arg1 by arg2 and stores the remainder in arg3"
  (declare (ignore op))
  (check-type arg1 (integer 0 15))
  (check-type arg2 (integer 0 15))
  (check-type arg3 (integer 0 15))

  (let* ((val1 (cpu/register:get-value (nth arg1 (cpu/core:registers core))))
         (val2 (cpu/register:get-value (nth arg2 (cpu/core:registers core))))
         (reg (nth arg3 (cpu/core:registers core))))
    (cpu/register:set-value reg (%div core val1 val2 #'mod))))

(defmethod cpu/core:execute ((core cpu/core:cpu) (op (eql :smod)) arg1 arg2 arg3)
  "Signed mod arg1 by arg2 and stores the remainder in arg3"
  (declare (ignore op))
  (check-type arg1 (integer 0 15))
  (check-type arg2 (integer 0 15))
  (check-type arg3 (integer 0 15))

  (let* ((val1 (cpu/register:get-value (nth arg1 (cpu/core:registers core))))
         (val2 (cpu/register:get-value (nth arg2 (cpu/core:registers core))))
         (reg (nth arg3 (cpu/core:registers core))))
    (cpu/register:set-value reg (%div core val1 val2 #'mod :signed t))))
