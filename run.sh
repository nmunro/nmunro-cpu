#!/usr/bin/env sh

sbcl --eval '(asdf:load-system :cpu)' --eval '(cpu:main #p"program-load-store.bin")' --quit
