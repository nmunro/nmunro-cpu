(defsystem "cpu"
  :version "0.0.1"
  :author "NMunro"
  :license "BSD"
  :depends-on (:cl-ascii-table
               :cl-charms)
  :components ((:module "src"
                :components
                ((:file "utils")
                 (:file "register")
                 (:file "core")
                 (:file "instruction-set")
                 (:file "memory")
                 (:file "mmu")
                 (:file "rom")
                 (:file "main"))))
  :description "A custom cpu"
  :in-order-to ((test-op (test-op "cpu/tests"))))

(defsystem "cpu/tests"
  :author "NMunro"
  :license "BSD"
  :depends-on ("cpu"
               "rove")
  :components ((:module "tests"
                :components
                ((:file "main"))))
  :description "Test system for cpu"
  :perform (test-op (op c) (symbol-call :rove :run c)))
