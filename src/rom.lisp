(uiop:define-package cpu/rom
  (:use #:cl)
  (:export #:init))

(in-package #:cpu/rom)

(defparameter *boot-logo*
  (list
   (cpu/utils:encode-bg-pixels "##  # #   # #   # ##  # ####   ###     #### ####  #   #")
   (cpu/utils:encode-bg-pixels "### # ## ## #   # ### # #   # #   #   #     #   # #   #")
   (cpu/utils:encode-bg-pixels "# ### # # # #   # # ### ####  #   #   #     ####  #   #")
   (cpu/utils:encode-bg-pixels "#  ## #   # #   # #  ## #  #  #   #   #     #     #   #")
   (cpu/utils:encode-bg-pixels "#   # #   #  ###  #   # #   #  ###     #### #      ### ")
   (cpu/utils:encode-bg-pixels "                                                       ")
   (cpu/utils:encode-bg-text   "              NMunro 16-bit Teaching CPU               ")))

(defparameter *line-offsets* (list #x000 #x050 #x0A0 #x0F0
                                   #x140 #x190 #x1E0 #x230
                                   #x280 #x2D0 #x320 #x370
                                   #x3C0 #x410 #x460 #x4B0
                                   #x500 #x550 #x5A0 #x5F0
                                   #x640 #x690 #x6E0 #x730))

(defun display-line (line counter)
  (loop :for item :across line
        :for byte = (if (characterp item) (char-code item) item)
        :for num = (+ (nth counter *line-offsets*) 8) :then (1+ num)
        :do (cpu/mmu:write-address num :video byte)))

(defun scan-for-program (cpu)
  (unless (remove 0 (loop :for x :from #xC00 :to #xFFF :collect (cpu/mmu:read-address x :user)))
    (setf (cpu/core:zero cpu) 1)))

(defun load-program (program)
  (with-open-file (stream program :direction :input :if-does-not-exist :error :element-type '(unsigned-byte 8))
    (loop :for addr = #xC00 :then (1+ addr)
          :for byte = (read-byte stream nil :eof)
          :until (eq byte :eof)
          :do (cpu/mmu:write-address addr :user byte))))

(defun init (cpu program)
  (loop :for line :in *boot-logo*
        :for line-counter = 1 :then (1+ line-counter)
        :do (display-line line line-counter))

  (setf (cpu/core:sp cpu) #x800)
  (setf (cpu/core:pc cpu) #xC00)

  (when program
    (load-program program))

  (scan-for-program cpu)

  (if (cpu/core:zero cpu)
    (loop :for char :across "Warning: No bootable program found!"
          :for num = (first (last *line-offsets*)) :then (1+ num)
          :do (cpu/memory:write-memory num (char-code (character char))))

    (loop :for char :across "Loaded user progam!"
          :for num = (first (last *line-offsets*)) :then (1+ num)
          :do (cpu/memory:write-memory num (char-code (character char))))))
