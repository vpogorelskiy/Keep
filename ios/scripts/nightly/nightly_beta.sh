#!/bin/zsh
# Nightly TestFlight upload, started by launchd (com.vpogorelskiy.keep.nightly, see install_nightly.sh).
# Moves the nightly worktree to the fresh origin/skip (KEEP_NIGHTLY_REF overrides it; `skip` until KEEP-141
# points it back at main) and runs
# `bundle exec fastlane nightly_beta`, which uploads only when the app changed since the last
# nightly/* tag. Output goes to a dated log in ~/Library/Logs/KeepNightly/. A failure posts a macOS
# notification; test failures also create a durable backlog fix task. Runbook: ios/doc/NIGHTLY_BETA.md,
# ADR 0055.
#
# zsh reads ~/.zshenv, which is where APP_STORE_CONNECT_API_KEY_* usually live. They can also go in
# ~/.config/keep/nightly.env. Pause the nightly by creating ~/.config/keep/nightly.paused.
#
# Everything runs inside main(): zsh parses the whole function before running it, so the checkout of
# a newer version of this file below can't change the script halfway through.

SCRIPT_DIR=${0:A:h}

main() {
  emulate -L zsh
  setopt pipe_fail

  local repo=${KEEP_NIGHTLY_REPO:-${SCRIPT_DIR:h:h:h}}
  local script_dir=$SCRIPT_DIR
  local target=${KEEP_NIGHTLY_REF:-origin/skip}
  local config_dir=$HOME/.config/keep
  local log_dir=$HOME/Library/Logs/KeepNightly
  local log_keep=30
  local dry_run=false
  local result=failed step=checks reason="" summary=""
  local started_at started_epoch

  while (( $# )); do
    case $1 in
      --dry-run) dry_run=true; shift ;;
      *) print -u2 "Unknown option $1"; return 2 ;;
    esac
  done

  if [[ -e $config_dir/nightly.paused ]]; then
    print "Keep nightly is paused ($config_dir/nightly.paused); skipping."
    return 0
  fi

  mkdir -p $log_dir || return 1
  local log=$log_dir/$(date +%Y-%m-%d-%H%M).log
  exec >>$log 2>&1

  export PATH="/Applications/Orca.app/Contents/Resources/bin:$HOME/.rbenv/shims:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"
  export LANG=en_US.UTF-8 LC_ALL=en_US.UTF-8
  # SKIP_DOCS: fastlane would rewrite fastlane/README.md whenever the committed one is stale, and a
  # dirty worktree stops every later run.
  export FASTLANE_SKIP_UPDATE_CHECK=1 FASTLANE_HIDE_CHANGELOG=1 FASTLANE_SKIP_DOCS=1
  [[ -r $config_dir/nightly.env ]] && source $config_dir/nightly.env
  source $script_dir/nightly_power.sh

  started_at=$(date -u +%Y-%m-%dT%H:%M:%SZ)
  started_epoch=$(date +%s)
  print "=== Keep nightly beta $(date '+%Y-%m-%d %H:%M:%S') in $repo"

  if ! $script_dir/install_nightly.sh --check --path "$repo"; then
    print "WARNING: the installed launchd agent is missing or out of date; run $script_dir/install_nightly.sh --time <HH:MM>"
  fi

  step="power check"
  local power
  power=$(nightly_power_source) || fail "Couldn't determine the power source from pmset -g batt" $log
  print "Power: $power"
  if [[ $power == battery ]]; then
    result=skipped
    step="power check"
    reason="skipped: on battery"
    summary=$reason
    print "$reason"
    write_last_run "$result" "$step" "$reason" "$summary" "$log" "$started_at" "$started_epoch" "$log_dir"
    print "=== Done $(date '+%H:%M:%S')"
    return 0
  fi

  if [[ $dry_run == false ]]; then
    local var
    for var in APP_STORE_CONNECT_API_KEY_KEY_ID APP_STORE_CONNECT_API_KEY_ISSUER_ID APP_STORE_CONNECT_API_KEY_KEY_FILEPATH; do
      [[ -n ${(P)var} ]] || fail "$var isn't set (~/.zshenv or $config_dir/nightly.env)" $log
    done
    [[ -r ${~APP_STORE_CONNECT_API_KEY_KEY_FILEPATH} ]] \
      || fail "Can't read the API key file $APP_STORE_CONNECT_API_KEY_KEY_FILEPATH" $log
  fi

  step="worktree check"
  cd $repo || fail "No nightly worktree at $repo (run ios/scripts/nightly/install_nightly.sh)" $log
  remove_merged_icons
  step="git fetch"
  git fetch origin --tags --prune --quiet || fail "git fetch failed" $log
  local dirty
  dirty=$(git status --porcelain) || fail "git status failed" $log
  [[ -z $dirty ]] || fail "The nightly worktree has local changes; clean $repo" $log
  step="git checkout"
  git checkout --detach --quiet $target || fail "Couldn't check out $target" $log
  # A switch between main and skip leaves the other layout's merged icons unignored.
  remove_merged_icons
  print "Target: $(git log -1 --format='%h %s')"

  step="bundle"
  cd ios || fail "No ios/ folder in $repo" $log
  bundle check >/dev/null || bundle install --quiet || fail "bundle install failed" $log

  local status_file
  status_file=$(mktemp -t keep-nightly) || fail "mktemp failed" $log
  local -a fastlane_args
  if [[ $dry_run == true ]]; then
    fastlane_args=(nightly_beta dry_run:true)
  else
    fastlane_args=(nightly_beta)
  fi
  step="fastlane"
  # -s prevents system sleep while AC-powered; -i prevents idle sleep. Keep the lid open: macOS can
  # still sleep a closed laptop regardless of caffeinate.
  ET_NIGHTLY_STATUS_FILE=$status_file ET_NIGHTLY_LOG=$log caffeinate -s -i bundle exec fastlane "${fastlane_args[@]}"
  local exit_code=$?
  summary=$(<$status_file)
  rm -f $status_file

  # Keep the newest $log_keep dated logs (launchd's own output goes to launchd.out next to them).
  local logs=($log_dir/[0-9]*.log(Nom))
  local old_logs=(${logs[log_keep + 1,-1]})
  (( ${#old_logs} )) && rm -f -- $old_logs

  if (( exit_code != 0 )); then
    reason=${summary:-fastlane nightly_beta exited with $exit_code}
    fail "$reason" $log
  fi

  if [[ $summary == No\ app\ changes* ]]; then
    result=no_changes
  elif [[ $summary == Uploaded\ build* ]]; then
    result=uploaded
  elif [[ $dry_run == true ]]; then
    result=dry_run
  else
    result=uploaded
  fi
  write_last_run "$result" "$step" "$reason" "$summary" "$log" "$started_at" "$started_epoch" "$log_dir"
  print "=== Done $(date '+%H:%M:%S')"
}

# scripts/merge_icons.py copies the private icons into the Icons package, which is in ios/Packages on main
# and in shared on skip; each branch ignores only its own copies. Deletes an untracked file there only when
# the private folder holds the very same file; anything else stays and stops the run.
remove_merged_icons() {
  local source_dir=$HOME/.config/keep/icons/ColorfulIcons.xcassets/Colorful
  local resources=Core/Icons/Sources/Icons/Resources/ColorfulIcons.xcassets/Colorful
  local file copy removed=0
  git ls-files -z --others --exclude-standard -- ios/Packages/$resources shared/$resources |
    while IFS= read -r -d '' file; do
      copy=$source_dir/${file#*/Colorful/}
      if [[ -f $file && ! -L $file ]] && cmp -s -- $file $copy; then
        rm -f -- $file && (( ++removed ))
        rmdir -- ${file:h} 2>/dev/null
      fi
    done
  (( removed )) && print "Removed $removed merged private icon files left by another branch"
  return 0
}

# Atomic last-run record. The fix task is the durable after-night report; this file is the local record
# for skips, successes and failures, not a second notification channel.
write_last_run() {
  local result=$1 step=$2 reason=$3 summary=$4 log=$5 started_at=$6 started_epoch=$7 log_dir=$8
  python3 - "$log_dir/last-run.json" "$result" "$step" "$reason" "$summary" "$log" "$started_at" "$started_epoch" <<'PY'
import json
import re
import sys
import time
from pathlib import Path

path, result, step, reason, summary, log, started_at, started_epoch = sys.argv[1:]
fix_task = re.search(r"\bKEEP-\d+\b", summary)
data = {
    "result": result,
    "step": step,
    "reason": reason,
    "summary": summary,
    "fix_task": fix_task.group(0) if fix_task else None,
    "log": log,
    "started_at": started_at,
    "finished_at": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()),
    "duration_seconds": max(0, int(time.time()) - int(started_epoch)),
}
tmp = Path(str(path) + ".tmp")
tmp.write_text(json.dumps(data, indent=2) + "\n", encoding="utf-8")
tmp.replace(path)
PY
  if (( $? != 0 )); then
    print "WARNING: couldn't write $log_dir/last-run.json"
  fi
}

# Logs the reason, records the failed run, posts a macOS notification and exits non-zero. The locals in
# main are visible here through zsh's dynamic scoping.
fail() {
  local reason=$1 log=$2
  print -u2 "FAILED: $reason"
  write_last_run failed "$step" "$reason" "$summary" "$log" "$started_at" "$started_epoch" "$log_dir"
  if [[ $summary == *"fix task KEEP-"* && $summary != *"fix task:"* ]]; then
    print "Report: $summary"
  else
    osascript \
      -e 'on run argv' \
      -e 'display notification (item 2 of argv) with title "Keep nightly beta failed" subtitle (item 1 of argv) sound name "Basso"' \
      -e 'end run' \
      "$reason" "Log: ${log/#$HOME/~}" >/dev/null 2>&1
  fi
  exit 1
}

main "$@"; exit $?
