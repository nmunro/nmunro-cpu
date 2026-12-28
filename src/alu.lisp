(uiop:define-package cpu/alu
  (:use #:cl))

(in-package #:cpu/alu)

(defmethod cpu/core:execute ((core cpu/core:cpu) (op (eql :add)) arg1 arg2 arg3)
  "Adds the data in two registers"
  (declare (ignore op))
  (check-type arg1 (integer 0 15))
  (check-type arg2 (integer 0 15))
  (check-type arg3 (integer 0 15))

  (let* ((reg1 (nth arg1 (cpu/core:registers core)))
         (reg2 (nth arg2 (cpu/core:registers core)))
         (reg3 (nth arg3 (cpu/core:registers core)))
         (res (+ (cpu/register:get-value reg1) (cpu/register:get-value reg2)))
         (upper-bound (logand #xFFFF res)))
    ;; @TODO: Continue here
    (cpu/register:set-value reg3 upper-bound)))

(defmethod cpu/core:execute ((core cpu/core:cpu) (op (eql :sub)) arg1 arg2 arg3)
  "Subtracts the data in two registers"
  (declare (ignore op)))

(defmethod cpu/core:execute ((core cpu/core:cpu) (op (eql :mul)) arg1 arg2 arg3)
  "Multiplies the data in two registers"
  (declare (ignore op)))

(defmethod cpu/core:execute ((core cpu/core:cpu) (op (eql :div)) arg1 arg2 arg3)
  "Divides the data in two registers, the lower byte stores the quotient, the higher byte the remainer"
  (declare (ignore op)))

