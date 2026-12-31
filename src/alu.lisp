(uiop:define-package cpu/alu
  (:use #:cl)
  (:export #:zero-division-error))

(in-package #:cpu/alu)

(defparameter *signed-min* #x8000) ; signed integer -1 #x7FFF is 32767 with #x8000 being -32768

(define-condition zero-division-error (error)
  ()
  (:report (lambda (c stream)
             (declare (ignore c))
             (format stream "Division By Zero"))))

(defun %ones-complement (x register-width)
  "Inverts all 16 bits of a word."
  (check-type x (unsigned-byte 16))

  (logxor x register-width))

(defun %twos-complement (x register-width)
  "Performs 2s compliment to get the negative of a given number"
  (check-type x (unsigned-byte 16))

  (logand (1+ (%ones-complement x register-width)) register-width))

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
         (wrapped (logand res (cpu/core:register-width core))))
    (setf (cpu/core:zero core) (if (%zero-p wrapped) 1 0))
    (setf (cpu/core:negative core) (if (%negative-p wrapped) 1 0))
    (setf (cpu/core:carry core) (if (%carry-p res) 1 0))
    (setf (cpu/core:overflow core) (if (%overflow-p val1 val2 wrapped) 1 0))
    wrapped))

(defun %div (core val1 val2 div-fn &key (signed nil))
  (when (= 0 val2)
    (error 'zero-division-error))

  (let* ((res (funcall div-fn (if signed (%to-signed val1) val1) (if signed (%to-signed val2) val2)))
         (wrapped (logand res (cpu/core:register-width core))))
      (setf (cpu/core:zero core) (if (%zero-p wrapped) 1 0))
      (setf (cpu/core:negative core) (if (%negative-p wrapped) 1 0))
      (setf (cpu/core:carry core) 0) ;; Will always be zero
      (setf (cpu/core:overflow core) (if signed (%signed-overflow val1 val2 :fn div-fn) 0))
      wrapped))

(defun %shift (core arg1 arg2 &key (signed nil))
  (let* ((raw-src (cpu/register:get-value (nth arg1 (cpu/core:registers core))))
         (src (if signed (%to-signed raw-src) raw-src))
         (amt (if (logbitp 7 arg2) (- arg2 #x100) arg2))
         (res (if (>= amt #x10) #b0 (logand (ash src amt) (cpu/core:register-width core)))))
      (setf (cpu/core:zero core) (if (%zero-p res) 1 0))
      (setf (cpu/core:negative core) (if (%negative-p res) 1 0))
      (setf (cpu/core:carry core) 0) ;; Will always be zero
      (setf (cpu/core:overflow core) 0)
    res))

(defun %bitwise (core arg1 arg2 fn)
  (let ((res (logand (funcall fn arg1 arg2) (cpu/core:register-width core))))
      (setf (cpu/core:zero core) (if (%zero-p res) 1 0))
      (setf (cpu/core:negative core) (if (%negative-p res) 1 0))
      (setf (cpu/core:carry core) 0)
      (setf (cpu/core:overflow core) 0)
    res))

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
    (cpu/register:set-value reg (%add core val1 (%ones-complement val2 (cpu/core:register-width core)) :carry 1))))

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
         (wrapped (logand res (cpu/core:register-width core))))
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

(defmethod cpu/core:execute ((core cpu/core:cpu) (op (eql :ash)) arg1 arg2 arg3)
  "Arithmetic shift"
  (declare (ignore op))
  (check-type arg1 (integer 0 15))
  (check-type arg2 (unsigned-byte 8))
  (check-type arg3 (integer 0 15))

  (let ((dest (nth arg3 (cpu/core:registers core))))
    (cpu/register:set-value dest (%shift core arg1 arg2 :signed t))))

(defmethod cpu/core:execute ((core cpu/core:cpu) (op (eql :lsh)) arg1 arg2 arg3)
  "Logical shift"
  (declare (ignore op))
  (check-type arg1 (integer 0 15))
  (check-type arg2 (unsigned-byte 8))
  (check-type arg3 (integer 0 15))

  (let ((dest (nth arg3 (cpu/core:registers core))))
    (cpu/register:set-value dest (%shift core arg1 arg2))))

(defmethod cpu/core:execute ((core cpu/core:cpu) (op (eql :not)) arg1 arg2 arg3)
  "Bitwise not"
  (declare (ignore op))
  (declare (ignore arg3))
  (check-type arg1 (integer 0 15))
  (check-type arg2 (integer 0 15))

  (let* ((val (cpu/register:get-value (nth arg1 (cpu/core:registers core))))
         (dest (nth arg2 (cpu/core:registers core)))
         (res (%ones-complement val (cpu/core:register-width core))))

    (setf (cpu/core:zero core) (if (%zero-p res) 1 0))
    (setf (cpu/core:negative core) (if (%negative-p res) 1 0))
    (setf (cpu/core:carry core) 0)
    (setf (cpu/core:overflow core) 0)
    (cpu/register:set-value dest res)))

(defmethod cpu/core:execute ((core cpu/core:cpu) (op (eql :neg)) arg1 arg2 arg3)
  "Arithmetic negation"
  (declare (ignore op))
  (declare (ignore arg3))
  (check-type arg1 (integer 0 15))
  (check-type arg2 (integer 0 15))

  (let* ((val (cpu/register:get-value (nth arg1 (cpu/core:registers core))))
         (dest (nth arg2 (cpu/core:registers core)))
         (res (%twos-complement val (cpu/core:register-width core))))
    (setf (cpu/core:zero core) (if (%zero-p res) 1 0))
    (setf (cpu/core:negative core) (if (%negative-p res) 1 0))
    (setf (cpu/core:carry core) 0)
    (setf (cpu/core:overflow core) (if (= val *signed-min*) 1 0))
    (cpu/register:set-value dest res)))

(defmethod cpu/core:execute ((core cpu/core:cpu) (op (eql :and)) arg1 arg2 arg3)
  "Bitwise and"
  (declare (ignore op))
  (check-type arg1 (integer 0 15))
  (check-type arg2 (integer 0 15))
  (check-type arg3 (integer 0 15))

  (let* ((val1 (cpu/register:get-value (nth arg1 (cpu/core:registers core))))
         (val2 (cpu/register:get-value (nth arg2 (cpu/core:registers core))))
         (dest (nth arg3 (cpu/core:registers core))))
    (cpu/register:set-value dest (%bitwise core val1 val2 #'logand))))

(defmethod cpu/core:execute ((core cpu/core:cpu) (op (eql :or)) arg1 arg2 arg3)
  "Bitwise or"
  (declare (ignore op))
  (check-type arg1 (integer 0 15))
  (check-type arg2 (integer 0 15))
  (check-type arg3 (integer 0 15))

  (let* ((val1 (cpu/register:get-value (nth arg1 (cpu/core:registers core))))
         (val2 (cpu/register:get-value (nth arg2 (cpu/core:registers core))))
         (dest (nth arg3 (cpu/core:registers core))))
    (cpu/register:set-value dest (%bitwise core val1 val2 #'logior))))

(defmethod cpu/core:execute ((core cpu/core:cpu) (op (eql :xor)) arg1 arg2 arg3)
  "Bitwise xor"
  (declare (ignore op))
  (check-type arg1 (integer 0 15))
  (check-type arg2 (integer 0 15))
  (check-type arg3 (integer 0 15))

  (let* ((val1 (cpu/register:get-value (nth arg1 (cpu/core:registers core))))
         (val2 (cpu/register:get-value (nth arg2 (cpu/core:registers core))))
         (dest (nth arg3 (cpu/core:registers core))))
    (cpu/register:set-value dest (%bitwise core val1 val2 #'logxor))))
