#!/bin/zsh
# Power-source parsing for nightly_beta.sh. Kept separate so the AC/battery decision can be tested
# without running the nightly. Prints "ac", "battery", or exits non-zero when pmset is unavailable.

nightly_power_source() {
  local output
  output=$(pmset -g batt 2>/dev/null) || return 1
  if [[ $output == *"Now drawing from 'AC Power'"* ]]; then
    print -r -- ac
  elif [[ $output == *"Now drawing from 'Battery Power'"* ]]; then
    print -r -- battery
  else
    return 2
  fi
}
