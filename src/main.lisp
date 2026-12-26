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

(defun draw-box (win left top inner-w inner-h &optional title)
  "Draw a bordered box with an optional TITLE starting at (LEFT, TOP)."
  (let* ((top-border
           (if (and title (> inner-w (+ (length title) 2)))
               (concatenate 'string "+-" title
                            (make-string (- inner-w (length title) 1) :initial-element #\-)
                            "+")
               (concatenate 'string "+" (make-string inner-w :initial-element #\-) "+")))
         (bottom-border
           (concatenate 'string "+" (make-string inner-w :initial-element #\-) "+"))
         (right (+ left inner-w 1))
         (bottom (+ top inner-h 1)))
    (charms:write-string-at-point win top-border left top)
    (charms:write-string-at-point win bottom-border left bottom)
    (loop :for y :from (1+ top) :to (+ top inner-h)
          :do (charms:write-string-at-point win "|" left y)
              (charms:write-string-at-point win "|" right y))
    bottom))

(defun right-column-width (screen-width left)
  "Return (VALUES BYTES-PER-ROW INNER-W) for the right-hand panels."
  (let* ((max-box-w (- screen-width left 2))
         (bytes-per-row (cond ((>= max-box-w 88) 32)
                              ((>= max-box-w 48) 16)
                              ((>= max-box-w 28) 8)
                              (t 0)))
         (inner-w (if (plusp bytes-per-row)
                      (+ 4 (* (/ bytes-per-row 2) 5) 2)
                      0)))
    (values bytes-per-row inner-w)))

(defun draw-memory (win screen-width screen-height)
  (declare (ignore screen-width screen-height))
  (let ((left 2)
        (top 2))
    (draw-box win left top 80 24 " Display (80x24) ")
    (let ((data (loop :for x :from #x000 :to #x7FF
                      :collect (cpu/mmu:read-address x :video)))
          (counter 0))
      (dotimes (y 24)
        (dotimes (x 80)
          (let ((memory-cell (code-char (nth counter data))))
            (charms:write-string-at-point win (string memory-cell) (+ left 1 x) (+ top 1 y))
            (incf counter)))))))

(defun draw-help (win screen-width screen-height)
  (declare (ignore screen-width))
  (let* ((left 2)
         (top 29)
         (max-bottom (- screen-height 3))
         (inner-h (- max-bottom top 1)))
    (when (plusp inner-h)
      (draw-box win left top 80 inner-h " Help ")
      (let ((lines '("Tab : Swap between Display and Memory views"
                     "q   : Quit")))
        (loop :for line :in lines
              :for row :from 0
              :while (< row inner-h)
              :do (charms:write-string-at-point win line (+ left 2) (+ top 1 row)))))))

(defun draw-registers (win left top inner-w screen-height)
  "Draw the bordered Registers panel and return its bottom row Y."
  (let* ((regs (cpu/core:registers *cpu*))
         (cols 4)
         (reg-rows (ceiling (length regs) cols))
         (inner-h (1+ reg-rows))
         (max-bottom (- screen-height 3))
         (sep (if (>= inner-w 76) "     |     " " | ")))
    (when (and (plusp inner-w) (<= (+ top inner-h 1) max-bottom))
      (let ((bottom (draw-box win left top inner-w inner-h " Registers "))
            (pc-sp (format nil "PC: #x~3,'0X (~D)   |   SP: #x~3,'0X (~D)"
                           (cpu/core:pc *cpu*) (cpu/core:pc *cpu*)
                           (cpu/core:sp *cpu*) (cpu/core:sp *cpu*))))
        (charms:write-string-at-point win (subseq pc-sp 0 (min (length pc-sp) (- inner-w 2)))
                                      (+ left 2) (+ top 1))
        (dotimes (row reg-rows)
          (let ((line
                  (with-output-to-string (s)
                    (dotimes (col cols)
                      (let ((idx (+ (* row cols) col)))
                        (when (< idx (length regs))
                          (when (plusp col)
                            (write-string sep s))
                          (format s "~4A ~5,'0D"
                                  (format nil "r~D:" idx)
                                  (cpu/register:get-value (nth idx regs)))))))))
            (charms:write-string-at-point win (subseq line 0 (min (length line) (- inner-w 2)))
                                          (+ left 2) (+ top 2 row))))
        bottom))))

(defun draw-stack (win left top bytes-per-row inner-w screen-height)
  (let* ((max-bottom (- screen-height 3))
         (max-rows (max 0 (- max-bottom top 1)))
         (total-rows (if (plusp bytes-per-row)
                         (ceiling 1024 bytes-per-row)
                         0))
         (visible-rows (min max-rows total-rows)))
    (when (and (plusp bytes-per-row) (plusp visible-rows))
      (draw-box win left top inner-w visible-rows " Stack (#x800..#xBFF) ")
      (dotimes (row visible-rows)
        (let* ((y (+ top 1 row))
               (base-addr (+ #x800 (* row bytes-per-row)))
               (row-end (min #xBFF (+ base-addr bytes-per-row -1)))
               (line
                 (with-output-to-string (s)
                   (format s "~3,'0X:" base-addr)
                   (loop :for addr :from base-addr :to row-end :by 2
                         :do (format s " ~2,'0X~2,'0X"
                                     (cpu/mmu:read-address addr :stack)
                                     (cpu/mmu:read-address (1+ addr) :stack))))))
          (charms:write-string-at-point win line (+ left 2) y))))))

(defun main ()
  (cpu/rom:init *cpu*)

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
                    win-a (format nil "Display + Registers + Stack (Active * Tab to swap) (~A/~A)" screen-width screen-height)
                    (lambda (win)
                      (draw-memory win screen-width screen-height)
                      (draw-help win screen-width screen-height)
                      (multiple-value-bind (bytes-per-row right-inner-w)
                          (right-column-width screen-width 86)
                        (let ((reg-bottom (draw-registers win 86 2 right-inner-w screen-height)))
                          (when reg-bottom
                            (draw-stack win 86 (+ reg-bottom 2) bytes-per-row right-inner-w screen-height))))))

                   (draw-card
                    win-b "Memory (Active * Tab to swap)"
                    (lambda (win)
                      (charms:write-string-at-point win "0000: 00 00 00 00 00 00 00 00" 2 2)
                      (charms:write-string-at-point win "Display: 0..2047 | Stack: 2048..3071" 2 4)
                      (charms:write-string-at-point win "Press Tab to swap to Registers, q to quit." 2 7))))

               (let ((ch (charms:get-char active-win :ignore-error t)))
                 (cond
                   ((member ch '(#\q #\Q)) (uiop:quit))
                   ((eql ch #\Tab)
                    (setf active-idx (- 1 active-idx)))))))
        (charms:destroy-window win-b)
        (charms:destroy-window win-a))))))
