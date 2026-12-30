#!/usr/bin/env sh

echo "Running: $1"

if [ -z "$1" ]; then
    sbcl --eval "(asdf:load-system :cpu)" --eval "(cpu:main)" --quit
else
    sbcl --eval "(asdf:load-system :cpu)" --eval "(cpu:main #p\"$1\")" --quit
fi
