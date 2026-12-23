(uiop:define-package cpu/utils
  (:use #:cl)
  (:export #:display-hex
           #:next-hex))

(in-package #:cpu/utils)

(defun display-hex (number)
  (format nil "~2,'0X" number))

(defun next-hex (num)
  (format nil "~X" (1+ (parse-integer num :radix 16))))
