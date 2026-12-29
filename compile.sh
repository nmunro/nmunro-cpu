#!/usr/bin/env sh

echo "Running: $1"
sbcl --eval "(asdf:load-system :cpu)" --eval "(cpu/compiler:process #p\"$1\")" --quit
