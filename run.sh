#!/usr/bin/env sh

echo "Running: $1"
sbcl --eval "(asdf:load-system :cpu)" --eval "(cpu:main #p\"$1\")" --quit
