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

(defgeneric fetch (core memory)
  (:documentation "Fetches the next instruction"))

(defgeneric decode (core memory)
  (:documentation "Decodes the next instruction"))

(defgeneric update-pc (core memory)
  (:documentation "Updates the program counter"))

(defgeneric execute (core memory)
  (:documentation "Executes the instruction"))

