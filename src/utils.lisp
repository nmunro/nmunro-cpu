(uiop:define-package cpu/utils
  (:use #:cl)
  (:export #:display-hex
           #:next-hex
           #:encode-bg-pixels
           #:encode-bg-text
           #:split-word
           #:join-word
           #:ones-complement
           #:twos-complement))

(in-package #:cpu/utils)

(defun display-hex (number)
  (format nil "~2,'0X" number))

(defun next-hex (num)
  (format nil "~X" (1+ (parse-integer num :radix 16))))

(defun encode-bg-pixels (str)
  "Convert a string into video bytes where #\\# becomes #x80 (solid background block)."
  (map 'vector (lambda (ch) (if (char= ch #\#) #x80 (char-code ch))) str))

(defun encode-bg-text (str)
  "Convert a string into video bytes with bit 7 (#x80) set for highlighted text."
  (map 'vector (lambda (ch) (logior (char-code ch) #x80)) str))

(defun split-word (word)
  "Splits a word, returns values as upper then lower"
  (check-type word (or (signed-byte 16) (unsigned-byte 16)))

  (values (ldb (byte 8 8) word) (ldb (byte 8 0) word)))

(defun join-word (b1 b2)
  "join a word from two bytes"
  (check-type b1 (unsigned-byte 8))
  (check-type b2 (unsigned-byte 8))

  (logior (ash b1 8) b2))

(defun ones-complement (x)
  "Inverts all 16 bits of a word."
  (check-type x (unsigned-byte 16))

  (logxor x #xFFFF))

(defun twos-complement (x)
  "Performs 2s compliment to get the negative of a given number"
  (check-type x (unsigned-byte 16))

  (let ((mask (1- (ash 1 16))))
    (logand (- x) mask)))
