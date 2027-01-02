SBCL          := sbcl
ASM_SOURCES   := $(wildcard bin/*.asm)
BIN_TARGETS   := $(ASM_SOURCES:.asm=.bin)
COMPILER_DEPS := src/instruction-set.lisp src/compiler.lisp

.PHONY: all rebuild clean run test help
.SECONDARY: $(BIN_TARGETS)

all: $(BIN_TARGETS)

bin/%.bin: bin/%.asm $(COMPILER_DEPS)
	@echo "Compiling $< -> $@"
	@$(SBCL) --non-interactive \
		--eval '(asdf:load-system :cpu)' \
		--eval '(cpu/compiler:process #p"$<")'

rebuild: clean
	@echo "Rebuilding all .asm files..."
	@$(SBCL) --non-interactive \
		--eval '(asdf:load-system :cpu)' \
		--eval '(dolist (f (sort (directory #p"bin/*.asm") (function string<) :key (function namestring))) (format t "Compiling ~A~%" (file-namestring f)) (cpu/compiler:process f))'

clean:
	rm -f bin/*.bin

run-%: bin/%.bin
	@echo "Running $<"
	@$(SBCL) --eval '(asdf:load-system :cpu)' --eval '(cpu:main :program #p"$<")' --quit

run:
ifdef PROG
	@$(MAKE) --no-print-directory run-$(PROG)
else
	@echo "Booting CPU with no program"
	@$(SBCL) --eval '(asdf:load-system :cpu)' --eval '(cpu:main)' --quit
endif

test:
	@$(SBCL) --non-interactive --eval '(asdf:test-system :cpu)'

help:
	@echo "Usage:"
	@echo "  make                  Compile any out-of-date bin/*.asm -> bin/*.bin"
	@echo "  make rebuild          Delete all bin/*.bin and recompile every bin/*.asm in one SBCL session"
	@echo "  make bin/<name>.bin   Compile a single assembly file"
	@echo "  make run-<name>       Compile (if needed) and run bin/<name>.bin"
	@echo "  make run              Boot CPU with no program (or: make run PROG=<name>)"
	@echo "  make clean            Delete all bin/*.bin files"
	@echo "  make test             Run the Rove test suite"
