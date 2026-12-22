(uiop:define-package cpu/rom
  (:use #:cl)
  (:export #:init))

(in-package #:cpu/rom)

(defparameter *line-offsets* (list "00" "05" "0A" "0F" "14" "19" "1E" "23" "28" "2D" "32" "37" "3C" "41" "46" "4B" "50" "55" "5A" "5F" "64" "69" "6E" "73" "78"))


(defun init ()
  (let ((lines (uiop:read-file-lines #p"~/dev/common-lisp/cpu/data/boot.txt")))
    (loop :for line :in lines
          :for counter = 1 :then (1+ counter)
          :do (cpu/memory:write-memory (nth counter *line-offsets*) "8" line))))
