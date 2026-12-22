(uiop:define-package cpu/utils
  (:use #:cl)
  (:export #:encode-byte
           #:decode-byte
           #:display-hex
           #:next-hex))

(in-package #:cpu/utils)


(defun encode-byte (data)
  (write-to-string (char-code data) :base 16))

(defun decode-byte (data)
  (code-char (parse-integer data :radix 16)))

(defun display-hex (number)
  (format nil "~2,'0X" number))

(defun next-hex (num)
  (format nil "~X" (1+ (parse-integer num :radix 16))))
