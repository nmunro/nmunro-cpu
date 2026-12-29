(uiop:define-package cpu/alu
  (:use #:cl))

(in-package #:cpu/alu)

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

(defun %mul-overflow-p (num1 num2)
  "Returns T if the result of multiplying num1 and num2 doesn't fit in 16 bits"
  (not (typep (* (%to-signed num1) (%to-signed num2)) '(unsigned-byte 16))))

(defun %add (core val1 val2 &optional (carry 0))
  "Adder, also performs subtraction via a + (~b) + 1, when (C)arry is set to 1 we did NOT borrow"
  (let* ((res (+ val1 val2 carry))
         (wrapped (logand res #xFFFF)))
    (setf (cpu/core:zero core) (if (%zero-p wrapped) 1 0))
    (setf (cpu/core:negative core) (if (%negative-p wrapped) 1 0))
    (setf (cpu/core:carry core) (if (%carry-p res) 1 0))
    (setf (cpu/core:overflow core) (if (%overflow-p val1 val2 wrapped) 1 0))
    wrapped))

(defmethod cpu/core:execute ((core cpu/core:cpu) (op (eql :add)) arg1 arg2 arg3)
  "Adds the data in two registers"
  (declare (ignore op))
  (check-type arg1 (integer 0 15))
  (check-type arg2 (integer 0 15))
  (check-type arg3 (integer 0 15))

  (let* ((reg1 (nth arg1 (cpu/core:registers core)))
         (reg2 (nth arg2 (cpu/core:registers core)))
         (reg3 (nth arg3 (cpu/core:registers core)))
         (res (%add core (cpu/register:get-value reg1) (cpu/register:get-value reg2))))
    (cpu/register:set-value reg3 res)))

(defmethod cpu/core:execute ((core cpu/core:cpu) (op (eql :sub)) arg1 arg2 arg3)
  "Subtracts the data in two registers"
  (declare (ignore op))
  (check-type arg1 (integer 0 15))
  (check-type arg2 (integer 0 15))
  (check-type arg3 (integer 0 15))

  (let* ((reg1 (nth arg1 (cpu/core:registers core)))
         (reg2 (nth arg2 (cpu/core:registers core)))
         (reg3 (nth arg3 (cpu/core:registers core)))
         (res (%add core (cpu/register:get-value reg1) (cpu/utils:ones-complement (cpu/register:get-value reg2)) 1)))
    (cpu/register:set-value reg3 res)))

(defmethod cpu/core:execute ((core cpu/core:cpu) (op (eql :mul)) arg1 arg2 arg3)
  "Multiplies the data in two registers"
  (declare (ignore op))
  (check-type arg1 (integer 0 15))
  (check-type arg2 (integer 0 15))
  (check-type arg3 (integer 0 15))

  (let* ((reg1 (nth arg1 (cpu/core:registers core)))
         (reg2 (nth arg2 (cpu/core:registers core)))
         (reg3 (nth arg3 (cpu/core:registers core)))
         (val1 (cpu/register:get-value reg1))
         (val2 (cpu/register:get-value reg2))
         (res (* val1 val2))
         (wrapped (logand res #xFFFF)))
    (setf (cpu/core:zero core) (if (%zero-p wrapped) 1 0))
    (setf (cpu/core:negative core) (if (%negative-p wrapped) 1 0))
    (setf (cpu/core:carry core) (if (%carry-p res) 1 0))
    (setf (cpu/core:overflow core) (if (%mul-overflow-p val1 val2) 1 0))
    (cpu/register:set-value reg3 wrapped)))

(defmethod cpu/core:execute ((core cpu/core:cpu) (op (eql :div)) arg1 arg2 arg3)
  "Divides the data in two registers, the lower byte stores the quotient, the higher byte the remainer"
  (declare (ignore op)))
