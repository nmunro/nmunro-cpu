(uiop:define-package cpu/core
  (:use #:cl)
  (:export #:cpu
           #:pc
           #:sp
           #:registers
           #:fetch
           #:decode
           #:update-pc
           #:execute))

(in-package #:cpu/core)

(defclass cpu ()
  ((program-counter :initarg :pc        :initform 0                                :accessor pc)
   (registers       :initarg :registers :initform (error "Must provide registers") :reader registers)
   (stack-pointer   :initarg :sp        :initform 0                                :accessor sp))
  (:documentation "A core provides a way to dispatch execute methods on specialist modules"))

(defgeneric fetch (core)
  (:documentation "Fetches the next instruction")
  (:method ((core cpu))
    (let ((random-register (nth (random 16) (registers core)))
          (random-value (random 1024)))
      (cpu/register:set-value random-register random-value))))

(defgeneric decode (core)
  (:documentation "Decodes the next instruction"))

(defgeneric update-pc (core)
  (:documentation "Updates the program counter"))

(defgeneric execute (core)
  (:documentation "Executes the instruction"))

