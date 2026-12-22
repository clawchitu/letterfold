#!/bin/bash
# limit.sh SECONDS COMMAND...: runs the command, gives up on it after that long, and always succeeds (macOS has no timeout).
perl -e 'alarm shift; exec @ARGV' "$@" 2>/dev/null || true
