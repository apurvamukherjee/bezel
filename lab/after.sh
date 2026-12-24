#!/bin/bash
OUT=$1
say() { echo; echo "=== $* ($SECONDS s)"; }
say app
VERSION=0.4.0 BUILD=7 scripts/build-app.sh 2>&1 | tail -3
