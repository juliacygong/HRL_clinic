#!/bin/bash
# Local macOS sim runner: brew JDK21 + verilator + mill
export JAVA_HOME=/opt/homebrew/opt/openjdk@21
export PATH="$(cd "$(dirname "$0")" && pwd)/.toolbin:$JAVA_HOME/bin:/opt/homebrew/bin:$PATH"
cd "$(dirname "$0")"
exec mill "$@"
