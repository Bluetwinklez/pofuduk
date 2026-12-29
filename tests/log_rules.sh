BAD='SCRIPT ERROR|SHADER ERROR|^ERROR|FAIL|Parse Error|Compile Error|were leaked|was leaked|leaked at exit|still in use at exit'

log_bad() {
  local allowed=tests/log_allowed.txt
  if [[ -f $allowed ]]; then
    grep -aE "$BAD" "$1" | grep -aEv -f "$allowed"
  else
    grep -aE "$BAD" "$1"
  fi
}
