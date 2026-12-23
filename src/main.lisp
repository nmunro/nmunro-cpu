(uiop:define-package cpu
  (:use #:cl)
  (:export #:main))

(in-package #:cpu)

(defparameter *cpu* (make-instance 'cpu/core:cpu :registers (cpu/register:make-registers 16)))

(defun draw-panel (win title focused-p body-fn)
  "Clear WIN, draw a border, show TITLE with a focus marker, and render BODY-FN."
  (charms:clear-window win)
  (charms/ll:box (charms::window-pointer win) 0 0)
  (charms:write-string-at-point
   win
   (if focused-p
       (format nil "[~A *]" title)
       (format nil "[ ~A ]" title))
   2 0)
  (funcall body-fn win)
  (charms:refresh-window win))

(defun draw-card (win title body-fn)
  "Clear WIN, draw its border and TITLE, and render BODY-FN."
  (charms:clear-window win)
  (charms/ll:box (charms::window-pointer win) 0 0)
  (charms:write-string-at-point win (format nil "[ ~A ]" title) 2 0)
  (funcall body-fn win)
  (charms:refresh-window win))

(defun place-window (win top left)
  "Move WIN to (TOP, LEFT) in ncurses coordinates."
  (charms/ll:mvwin (charms::window-pointer win) top left))

(defun draw-memory (win screen-width screen-height)
  (declare (ignore screen-height))
  (charms:write-string-at-point win (make-string 81 :initial-element #\-) (- screen-width 84) 2)
  (charms:write-string-at-point win (make-string 81 :initial-element #\-) (- screen-width 85) 28)

  (loop :for x :from 2 :to 28 :do (charms:write-string-at-point win "|" (- screen-width 85) x))

  (let ((starting-offset `(,(- screen-width 84) 3))
        (data (loop :for x :from #x000 :to #x800 :collect (cpu/memory:read-memory x)))
        (counter 0))
    (dotimes (y 25)
      (dotimes (x 80)
        (let ((memory-cell (code-char (nth counter data))))
          (charms:write-string-at-point win (string memory-cell) (+ (car starting-offset) x) (+ (cadr starting-offset) y))
          (incf counter)))))
  (loop :for x :from 2 :to 28 :do (charms:write-string-at-point win "|" (- screen-width 4) x)))

(defun main ()
  (cpu/rom:init)
  (setf (cpu/core:sp *cpu*) 2049)
  (setf (cpu/core:pc *cpu*) 3072)

  (charms:with-curses ()
    (charms:disable-echoing)
    (charms:enable-raw-input :interpret-control-characters t)
    ;; Both windows have the same card size: width=80, height=24
    (multiple-value-bind (screen-height screen-width)
        (charms/ll:get-maxyx charms/ll:*stdscr*)
      (let* ((w (1- screen-width))
           (h (1- screen-height))
           (win-a (charms:make-window w h 0 0))
           (win-b (charms:make-window w h 999 999)) ; parked off-screen initially
           (active-idx 0))
      (charms:enable-non-blocking-mode win-a)
      (charms:enable-non-blocking-mode win-b)

      (charms/ll:wtimeout (charms::window-pointer win-a) 250)
      (charms/ll:wtimeout (charms::window-pointer win-b) 250)

      (unwind-protect
           (loop
             (let ((active-win (if (zerop active-idx) win-a win-b))
                   (hidden-win (if (zerop active-idx) win-b win-a)))
               ;; Keep hidden window off-screen; place active window at (0, 0)
               (place-window hidden-win 999 999)
               (place-window active-win 0 0)
               ;; Clear screen so old characters from the previous window don't linger
               (charms:clear-window charms:*standard-window*)
               (charms:refresh-window charms:*standard-window*)

               ;; @TODO implement fetch/execute cycle
               (cpu/core:fetch *cpu*)

               (if (zerop active-idx)
                   (draw-card
                    win-a (format nil "Display + Registers (Active * Tab to swap) (~A/~A)" screen-width screen-height)
                    (lambda (win)
                      (charms:write-string-at-point win (format nil "PC: ~A | SP: ~A" (cpu/core:pc *cpu*) (cpu/core:sp *cpu*)) 2 2)

                      (charms:write-string-at-point win (format nil "r0: ~A   | r1: ~A"
                                                                (cpu/register:get-value (nth 0 (cpu/core:registers *cpu*)))
                                                                (cpu/register:get-value (nth 1 (cpu/core:registers *cpu*)))) 2 4)

                      (charms:write-string-at-point win (format nil "r2: ~A   | r3: ~A"
                                                                (cpu/register:get-value (nth 2 (cpu/core:registers *cpu*)))
                                                                (cpu/register:get-value (nth 3 (cpu/core:registers *cpu*)))) 2 6)

                      (charms:write-string-at-point win (format nil "r4: ~A   | r5: ~A"
                                                                (cpu/register:get-value (nth 4 (cpu/core:registers *cpu*)))
                                                                (cpu/register:get-value (nth 5 (cpu/core:registers *cpu*)))) 2 8)

                      (charms:write-string-at-point win (format nil "r6: ~A   | r7: ~A"
                                                                (cpu/register:get-value (nth 6 (cpu/core:registers *cpu*)))
                                                                (cpu/register:get-value (nth 7 (cpu/core:registers *cpu*)))) 2 10)

                      (charms:write-string-at-point win (format nil "r8: ~A   | r9: ~A"
                                                                (cpu/register:get-value (nth 8 (cpu/core:registers *cpu*)))
                                                                (cpu/register:get-value (nth 9 (cpu/core:registers *cpu*)))) 2 12)

                      (charms:write-string-at-point win (format nil "r10: ~A   | r11: ~A"
                                                                (cpu/register:get-value (nth 10 (cpu/core:registers *cpu*)))
                                                                (cpu/register:get-value (nth 11 (cpu/core:registers *cpu*)))) 2 14)

                      (charms:write-string-at-point win (format nil "r12: ~A   | r13: ~A"
                                                                (cpu/register:get-value (nth 12 (cpu/core:registers *cpu*)))
                                                                (cpu/register:get-value (nth 13 (cpu/core:registers *cpu*)))) 2 16)

                      (charms:write-string-at-point win (format nil "r14: ~A   | r15: ~A"
                                                                (cpu/register:get-value (nth 14 (cpu/core:registers *cpu*)))
                                                                (cpu/register:get-value (nth 15 (cpu/core:registers *cpu*)))) 2 18)

                      (draw-memory win screen-width screen-height)
                      (charms:write-string-at-point win "Press Tab to swap to Memory, q to quit." 2 (- h 2))))

                   (draw-card
                    win-b "Memory (Active * Tab to swap)"
                    (lambda (win)
                      (charms:write-string-at-point win "0000: 00 00 00 00 00 00 00 00" 2 2)
                      (charms:write-string-at-point win "Display: 0..2047 | Stack: 2048..3071" 2 4)
                      (charms:write-string-at-point win "Press Tab to swap to Registers, q to quit." 2 7))))

               (let ((ch (charms:get-char active-win :ignore-error t)))
                 (cond
                   ((member ch '(#\q #\Q)) (return))
                   ((eql ch #\Tab)
                    (setf active-idx (- 1 active-idx)))))))
        (charms:destroy-window win-b)
        (charms:destroy-window win-a))))))
