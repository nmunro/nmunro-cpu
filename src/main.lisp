(uiop:define-package cpu
  (:use #:cl)
  (:export #:main))

(in-package #:cpu)

(defparameter *cpu* (make-instance 'cpu/core:cpu
                                   :registers (cpu/register:make-registers 16)
                                   :memory (cpu/memory:make-memory)))
(defparameter *video-bg-pair* 1)
(defparameter *debug-log* nil)
(defparameter *debug-log-limit* 64)

(defun log-message (control-string &rest args)
  "Append a formatted message to *DEBUG-LOG*, keeping up to *DEBUG-LOG-LIMIT* entries."
  (push (apply #'format nil control-string args) *debug-log*)
  (when (> (length *debug-log*) *debug-log-limit*)
    (setf *debug-log* (subseq *debug-log* 0 *debug-log-limit*))))

(defun init-video-colors ()
  "Initialize ncurses colors for bit-7 (#x80) video background cells and return the attribute."
  (if (not (eql (charms/ll:has-colors) charms/ll:false))
      (progn
        (charms/ll:start-color)
        (charms/ll:use-default-colors)
        (charms/ll:init-pair *video-bg-pair* charms/ll:color_black charms/ll:color_cyan)
        (charms/ll:color-pair *video-bg-pair*))
      charms/ll:a_reverse))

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
  (charms/ll:werase (charms::window-pointer win))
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
         (stack-inner-w (if (plusp bytes-per-row)
                            (+ 4 (* (/ bytes-per-row 2) 5) 2)
                            0))
         (inner-w (cond ((>= max-box-w 94) (max stack-inner-w 92))
                        (t stack-inner-w))))
    (values bytes-per-row inner-w)))

(defun draw-memory (win screen-width screen-height bg-attr)
  (declare (ignore screen-width screen-height))
  (let ((left 2)
        (top 2)
        (win-ptr (charms::window-pointer win)))
    (draw-box win left top 80 24 " Display (80x24) ")
    (let ((data (loop :for x :from #x000 :to #x7FF :collect (cpu/mmu:read-address (cpu/core:memory *cpu*) x :video)))
          (counter 0))
      (dotimes (y 24)
        (dotimes (x 80)
          (let* ((raw-byte (nth counter data))
                 (bg-p (logbitp 7 raw-byte))
                 (ascii (logand raw-byte #x7F))
                 (ch (if (zerop ascii) #\Space (code-char ascii))))
            (when bg-p
              (charms/ll:wattron win-ptr bg-attr))

            (charms:write-string-at-point win (string ch) (+ left 1 x) (+ top 1 y))

            (when bg-p
              (charms/ll:wattroff win-ptr bg-attr))

            (incf counter)))))))

(defun draw-special-registers (win screen-width screen-height)
  "Draw the Special Registers (PC, SP, Status) box under Display and return its bottom row Y."
  (declare (ignore screen-width))
  (let* ((left 2)
         (top 29)
         (inner-w 80)
         (inner-h 1)
         (max-bottom (- screen-height 3)))
    (when (<= (+ top inner-h 1) max-bottom)
      (let ((bottom (draw-box win left top inner-w inner-h " Special Registers "))
            (pc-sp (format nil "PC: ~3,'0X | SP: ~4,'0X | Status: ~16,'0B"
                           (cpu/core:pc *cpu*)
                           (cpu/core:sp *cpu*)
                           (cpu/core:status *cpu*))))
        (charms:write-string-at-point win (subseq pc-sp 0 (min (length pc-sp) (- inner-w 2)))
                                      (+ left 2) (+ top 1))
        bottom))))

(defparameter *help-lines*
  '("Tab : Swap between Display and Memory views"
    "q   : Quit"))

(defun draw-debug-log (win top bottom screen-width)
  "Draw the Debug Log box from TOP to BOTTOM (inclusive)."
  (declare (ignore screen-width))
  (let* ((left 2)
         (inner-w 80)
         (inner-h (- bottom top 1)))
    (when (plusp inner-h)
      (draw-box win left top inner-w inner-h " Debug Log ")
      (let ((visible (reverse (subseq *debug-log* 0 (min (length *debug-log*) inner-h)))))
        (loop :for line :in visible
              :for row :from 0
              :do (charms:write-string-at-point
                   win
                   (subseq line 0 (min (length line) (- inner-w 2)))
                   (+ left 2) (+ top 1 row)))))))

(defun draw-help (win screen-width screen-height)
  "Draw a compact Help box anchored at the bottom-left and return its top row Y."
  (declare (ignore screen-width))
  (let* ((left 2)
         (inner-h (length *help-lines*))
         (max-bottom (- screen-height 3))
         (top (- max-bottom inner-h 1)))
    (when (plusp top)
      (draw-box win left top 80 inner-h " Help ")
      (loop :for line :in *help-lines*
            :for row :from 0
            :do (charms:write-string-at-point win line (+ left 2) (+ top 1 row)))
      top)))

(defun draw-registers (win left top inner-w screen-height)
  "Draw the bordered Registers panel (16-bit binary) and return its bottom row Y."
  (let* ((regs (cpu/core:registers *cpu*))
         (sep "  ")
         (cell-w 21) ; "r15: 0000000000000000"
         (cols (cond ((>= (- inner-w 2) (+ (* 4 cell-w) (* 3 (length sep)))) 4)
                     ((>= (- inner-w 2) (+ (* 3 cell-w) (* 2 (length sep)))) 3)
                     ((>= (- inner-w 2) (+ (* 2 cell-w) (length sep))) 2)
                     (t 1)))
         (reg-rows (ceiling (length regs) cols))
         (inner-h reg-rows)
         (max-bottom (- screen-height 3)))
    (when (and (plusp inner-w) (<= (+ top inner-h 1) max-bottom))
      (let ((bottom (draw-box win left top inner-w inner-h " Registers ")))
        (dotimes (row reg-rows)
          (let* ((line
                   (with-output-to-string (s)
                     (dotimes (col cols)
                       (let ((idx (+ (* row cols) col)))
                         (when (< idx (length regs))
                           (when (plusp col)
                             (write-string sep s))
                           (format s "~4A ~16,'0B"
                                   (format nil "r~D:" idx)
                                   (logand (cpu/register:get-value (nth idx regs)) #xFFFF)))))))
                 (trimmed (subseq line 0 (min (length line) (- inner-w 2))))
                 (pad (max 1 (floor (- inner-w (length trimmed)) 2))))
            (charms:write-string-at-point win trimmed (+ left 1 pad) (+ top 1 row))))
        bottom))))

(defun draw-stack (win left top bytes-per-row inner-w screen-height)
  (let* ((max-bottom (- screen-height 3))
         (max-rows (max 0 (- max-bottom top 1)))
         (total-rows (if (plusp bytes-per-row)
                         (ceiling 1024 bytes-per-row)
                         0))
         (data-rows (min (max 0 (1- max-rows)) total-rows)))
    (when (and (plusp bytes-per-row) (plusp data-rows))
      (draw-box win left top inner-w (1+ data-rows) " Stack (#x800..#xBFF) ")
      (let* ((content-w (+ 4 (* (/ bytes-per-row 2) 5)))
             (pad (max 1 (floor (- inner-w content-w) 2)))
             (text-x (+ left 1 pad))
             (legend
               (with-output-to-string (s)
                 (write-string "    " s)
                 (loop :for offset :from 0 :below bytes-per-row :by 2
                       :do (format s " ~2,'0X~2,'0X" offset (1+ offset))))))
        (charms:write-string-at-point win legend text-x (+ top 1))
        (dotimes (row data-rows)
          (let* ((y (+ top 2 row))
                 (base-addr (+ #x800 (* row bytes-per-row)))
                 (row-end (min #xBFF (+ base-addr bytes-per-row -1)))
                 (line
                   (with-output-to-string (s)
                     (format s "~3,'0X:" base-addr)
                     (loop :for addr :from base-addr :to row-end :by 2
                           :do (format s " ~2,'0X~2,'0X"
                                       (cpu/mmu:read-address (cpu/core:memory *cpu*) addr :stack)
                                       (cpu/mmu:read-address (cpu/core:memory *cpu*) (1+ addr) :stack))))))
            (charms:write-string-at-point win line text-x y)))))))

(defun format-user-row (base-addr)
  "Format 16 bytes of :user memory starting at BASE-ADDR with 2-digit row offset."
  (with-output-to-string (s)
    (format s "~2,'0X:" (ash base-addr -4))
    (loop :for addr :from base-addr :below (+ base-addr 16)
          :do (format s " ~2,'0X" (cpu/mmu:read-address (cpu/core:memory *cpu*) addr :user)))))

(defun draw-user-memory (win screen-width screen-height)
  "Draw all 1024 bytes of :user memory (#xC00..#xFFF) in 16-byte rows with offset and cell legend."
  (let* ((left 2)
         (top 2)
         (half-w 51) ; "C0:" (3) + 16 * " 00" (48)
         (sep "  |  ")
         (max-box-w (- screen-width left 2))
         (two-col-p (>= max-box-w (+ half-w (length sep) half-w 4)))
         (one-col-p (>= max-box-w (+ half-w 4)))
         (inner-w (cond (two-col-p (+ half-w (length sep) half-w 2))
                        (one-col-p (+ half-w 2))
                        (t 0)))
         (max-bottom (- screen-height 4))
         (max-rows (max 0 (- max-bottom top 1)))
         (total-rows (if two-col-p 32 64))
         (data-rows (min (max 0 (1- max-rows)) total-rows)))
    (when (and (plusp inner-w) (plusp data-rows))
      (draw-box win left top inner-w (1+ data-rows) " User Memory (#xC00..#xFFF) ")
      (let* ((half-legend
               (with-output-to-string (s)
                 (write-string "   " s)
                 (loop :for cell :from 0 :below 16
                       :do (format s "  ~X" cell))))
             (legend (if two-col-p
                         (concatenate 'string half-legend sep half-legend)
                         half-legend)))
        (charms:write-string-at-point win legend (+ left 2) (+ top 1)))
      (dotimes (row data-rows)
        (let* ((y (+ top 2 row))
               (left-addr (+ #xC00 (* row 16)))
               (line (if two-col-p
                         (concatenate 'string
                                      (format-user-row left-addr)
                                      sep
                                      (format-user-row (+ #xE00 (* row 16))))
                         (format-user-row left-addr))))
          (charms:write-string-at-point win line (+ left 2) y))))))

(defun main (&optional program)
  (setf *debug-log* nil)
  (cpu/rom:init *cpu* program)

  (charms:with-curses ()
    (charms:disable-echoing)
    (charms/ll:curs-set 0)
    (charms:enable-raw-input :interpret-control-characters t)
    (let ((bg-attr (init-video-colors)))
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

              (if (zerop active-idx)
                  (draw-card
                    win-a (format nil "Display + Registers + Stack (Active * Tab to swap) (~A/~A)" screen-width screen-height)
                    (lambda (win)
                      (draw-memory win screen-width screen-height bg-attr)
                      (let ((special-bottom (draw-special-registers win screen-width screen-height))
                            (help-top (draw-help win screen-width screen-height)))
                        (when (and special-bottom help-top)
                          (draw-debug-log win (+ special-bottom 2) (- help-top 2) screen-width)))

                      (multiple-value-bind (bytes-per-row right-inner-w)
                          (right-column-width screen-width 86)
                        (let ((reg-bottom (draw-registers win 86 2 right-inner-w screen-height)))
                          (when reg-bottom
                            (draw-stack win 86 (+ reg-bottom 2) bytes-per-row right-inner-w screen-height))))))

                  (draw-card
                    win-b (format nil "Memory (Active * Tab to swap) (~A/~A)" screen-width screen-height)
                    (lambda (win)
                      (draw-user-memory win screen-width screen-height)
                      (charms:write-string-at-point win "Press Tab to swap to Display, q to quit." 2 (- h 2)))))

              (handler-case
                (unless (cpu/core:halt *cpu*)
                  (cpu/core:run *cpu*))

                (simple-type-error (c)
                  (declare (ignore c))
                  (log-message "ERROR: Invalid register")
                  (setf (cpu/core:halt *cpu*) 1))

                (cpu/alu:zero-division-error (c)
                  (log-message "ERROR: ~A" c)
                  (setf (cpu/core:halt *cpu*) 1))

                (cpu/mmu:memory-out-of-bounds-error (c)
                  (log-message "ERROR: ~A" c)
                  (setf (cpu/core:halt *cpu*) 1))

                (cpu/instruction-set:illegal-instruction-error (c)
                  (log-message "ERROR: ~A (PC: #x~3,'0X)" c (cpu/core:pc *cpu*))
                  (setf (cpu/core:halt *cpu*) 1)))

              (let ((ch (charms:get-char active-win :ignore-error t)))
                (cond
                  ((member ch '(#\q #\Q)) (return))
                  ((eql ch #\Tab)
                   (setf active-idx (- 1 active-idx))
                   ;; Clear screen so old characters from the previous window don't linger
                   (charms:clear-window charms:*standard-window*)
                   (charms:refresh-window charms:*standard-window*))))))


        (charms:destroy-window win-b)
        (charms:destroy-window win-a)))))))
