#!/usr/bin/env sh

sbcl --eval '(asdf:load-system :cpu)' --eval '(cpu:main)' --quit
