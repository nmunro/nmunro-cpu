(uiop:define-package cpu/rom
  (:use #:cl)
  (:export #:init))

(in-package #:cpu/rom)

(defparameter *line-offsets* (list #x000 #x050 #x0A0 #x0F0
                                   #x140 #x190 #x1E0 #x230
                                   #x280 #x2D0 #x320 #x370
                                   #x3C0 #x410 #x460 #x4B0
                                   #x500 #x550 #x5A0 #x5F0
                                   #x640 #x690 #x6E0 #x730
                                   #x780))

(defun display-line (line counter)
  (loop :for char :across line
        :for num = (+ (nth counter *line-offsets*) 8) :then (1+ num)
        :do (cpu/memory:write-memory num (char-code (character char)))))


(defun init (cpu)
  (let ((lines (uiop:read-file-lines #p"~/dev/common-lisp/cpu/data/boot.txt")))
    (loop :for line :in lines
          :for line-counter = 1 :then (1+ line-counter)
          :do (display-line line line-counter)))

  (setf (cpu/core:sp cpu) #x800)
  (setf (cpu/core:pc cpu) #xC00))
