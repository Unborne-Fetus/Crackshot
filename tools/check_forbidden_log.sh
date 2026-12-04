#!/usr/bin/env bash
# Reject errors even when the process prints a success marker and exits zero.
# A negated grep under errexit does not fail the calling shell.
set -euo pipefail
pattern=$1
path=$2
status=0
grep -E -- "$pattern" "$path" || status=$?
case "$status" in
  1) exit 0 ;;
  0) printf 'Unexpected output in %s\n' "$path" >&2 ;;
  *) printf 'Could not check %s (grep exit %s)\n' "$path" "$status" >&2 ;;
esac
exit 1
