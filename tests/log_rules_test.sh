#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
source tests/log_rules.sh

bad=$(cat <<'EOF'
SHADER ERROR: x
   SCRIPT ERROR: x
ERROR: 3 RID allocations ... leaked at exit.
WARNING: 2 ObjectDB instances were leaked at exit
WARNING: 1 RID of type "Canvas" was leaked.
FAIL  x
ERROR: WASAPI: init_output_device error.
ERROR: Condition "hr != ..." is true. Returning: ERR_CANT_OPEN
Parse Error: x
Compile Error: x
WARNING: resources still in use at exit
EOF
)
good=$(cat <<'EOF'
WARNING: Save cannot be read, trying the backup
   at: push_warning (...)
WARNING: Save could not be written, will try again
   at: push_warning (...)
WARNING: Exponent too high
   at: built_in_strtod (...)
WARNING: All audio drivers failed, falling back to the dummy driver.
ok   no orphans
RESULT h_hub_leak: ok
ORPHANS AT END:
EOF
)
actual=$(printf '%s\n' "$good" "$bad" | log_bad -)
if [[ $actual != "$bad" ]]; then
  printf 'FAIL log rules\n%s\n' "$actual"
  exit 1
fi
echo "RESULT log_rules: ok"
