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
        (data (cpu/memory:read-memory "00" "0" :count 2048))
        (counter 0))
    (dotimes (y 25)
      (dotimes (x 80)
        (let ((memory-cell (nth counter data)))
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
               (if (zerop active-idx)
                   (draw-card
                    win-a (format nil "Display + Registers (Active * Tab to swap) (~A/~A)" screen-width screen-height)
                    (lambda (win)
                      (charms:write-string-at-point win (format nil "PC: ~A | SP: ~A" (cpu/core:pc *cpu*) (cpu/core:sp *cpu*)) 2 2)
                      (charms:write-string-at-point win "r0: 00   | r1: 00" 2 4)
                      (charms:write-string-at-point win "r2: 00   | r3: 00" 2 6)
                      (charms:write-string-at-point win "r4: 00   | r5: 00" 2 8)
                      (charms:write-string-at-point win "r6: 00   | r7: 00" 2 10)
                      (draw-memory win screen-width screen-height)
                      (charms:write-string-at-point win "Press Tab to swap to Memory, q to quit." 2 30)))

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
