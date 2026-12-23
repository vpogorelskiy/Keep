#!/bin/zsh
# Installs the nightly TestFlight upload: a dedicated worktree on detached origin/skip (an existing one is
# moved to it; `skip` until KEEP-141 points it back at main) and the launchd agent com.vpogorelskiy.keep.nightly that runs nightly_beta.sh from it.
# Runbook: ios/doc/NIGHTLY_BETA.md.
#
#   install_nightly.sh [--path <dir>] [--time HH:MM]   install or update (default ~/Developer/keep-nightly, 03:00)
#   install_nightly.sh --check [--path <dir>]         compare the installed plist with the template; exit 1 when stale
#   install_nightly.sh --uninstall                     unload and remove the agent; the worktree stays
#
# Never uses sudo: the wake-up schedule (pmset) is printed for you to run.

emulate -L zsh
setopt err_exit pipe_fail

export PATH="/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"

label=com.vpogorelskiy.keep.nightly
nightly_path=$HOME/Developer/keep-nightly
run_time=03:00
uninstall=false
check=false
script_dir=${0:A:h}
agent_plist=$HOME/Library/LaunchAgents/$label.plist
domain=gui/$(id -u)

while (( $# )); do
  case $1 in
    --path)
      (( $# >= 2 )) || { print -u2 "--path needs a directory"; exit 2 }
      nightly_path=${2:a}; shift 2 ;;
    --time)
      (( $# >= 2 )) || { print -u2 "--time needs HH:MM"; exit 2 }
      run_time=$2; shift 2 ;;
    --uninstall) uninstall=true; shift ;;
    --check) check=true; shift ;;
    *) print -u2 "Unknown option $1"; exit 2 ;;
  esac
done

render_plist() {
  local destination=$1 hour=$2 minute=$3
  sed -e "s|__REPO__|$nightly_path|g" \
      -e "s|__HOME__|$HOME|g" \
      -e "s|__HOUR__|$hour|g" \
      -e "s|__MINUTE__|$minute|g" \
      $script_dir/$label.plist.template >$destination
}

if [[ $uninstall == true ]]; then
  launchctl bootout $domain/$label 2>/dev/null || true
  rm -f $agent_plist
  print "Removed $label. The worktree stays; remove it with: git worktree remove $nightly_path"
  exit 0
fi

if [[ $run_time =~ '^([01][0-9]|2[0-3]):([0-5][0-9])$' ]]; then
  hour=$((10#${match[1]}))
  minute=$((10#${match[2]}))
else
  print -u2 "--time takes HH:MM (24 h), not '$run_time'"
  exit 2
fi

if [[ $check == true ]]; then
  [[ -r $agent_plist ]] || { print -u2 "No installed agent at $agent_plist"; exit 1 }
  local installed_hour installed_minute
  installed_hour=$(plutil -extract StartCalendarInterval.Hour raw $agent_plist) || exit 1
  installed_minute=$(plutil -extract StartCalendarInterval.Minute raw $agent_plist) || exit 1
  local rendered
  rendered=$(mktemp -t keep-nightly-plist) || exit 1
  render_plist "$rendered" "$installed_hour" "$installed_minute"
  if cmp -s "$rendered" "$agent_plist"; then
    rm -f "$rendered"
    print "Installed agent is up to date: $agent_plist"
    exit 0
  fi
  rm -f "$rendered"
  print -u2 "Installed agent is stale: $agent_plist (run $script_dir/install_nightly.sh --path $nightly_path --time <HH:MM>)"
  exit 1
fi

# The main checkout this script belongs to (works from any of its worktrees).
main_repo=$(git -C $script_dir rev-parse --path-format=absolute --git-common-dir)
main_repo=${main_repo:h}

# KEEP-157 left the old worktree behind. Move it only when the Keep path is free, after dropping its
# per-worktree simulator. A cleanup failure is harmless and doesn't block the rename.
old_path=$HOME/Developer/wage-nightly
if [[ ! -d $nightly_path && -d $old_path && $nightly_path == $HOME/Developer/keep-nightly ]]; then
  if [[ -n $(git -C $old_path status --porcelain) ]]; then
    print -u2 "Old nightly worktree $old_path has local changes; clean it and run this again."
    exit 1
  fi
  if [[ -f $old_path/ios/Gemfile ]] && (cd $old_path/ios && bundle check >/dev/null 2>&1); then
    (cd $old_path/ios && bundle exec fastlane cleanup_worktree) \
      || print "WARNING: couldn't clean the old nightly simulator; continuing with the worktree move"
  fi
  mkdir -p ${nightly_path:h}
  git -C $main_repo worktree move $old_path $nightly_path
  print "Moved old nightly worktree: $old_path -> $nightly_path"
elif [[ -d $old_path && $nightly_path != $old_path ]]; then
  print "WARNING: leftover old nightly worktree at $old_path"
fi

if [[ -d $nightly_path ]]; then
  # Move it to the fresh origin/skip too, so the bootstrap step below doesn't run an old Fastfile.
  if [[ -n $(git -C $nightly_path status --porcelain) ]]; then
    print -u2 "Nightly worktree $nightly_path has local changes; clean it and run this again."
    exit 1
  fi
  git -C $nightly_path fetch origin --tags --prune --quiet
  git -C $nightly_path checkout --detach --quiet origin/skip
  print "Nightly worktree: $nightly_path (moved to origin/skip: $(git -C $nightly_path log -1 --format='%h %s'))"
else
  mkdir -p ${nightly_path:h}
  git -C $main_repo fetch origin --tags --quiet
  git -C $main_repo worktree add --detach $nightly_path origin/skip
  print "Nightly worktree: $nightly_path (created on origin/skip)"
fi

mkdir -p $HOME/Library/Logs/KeepNightly ${agent_plist:h}
render_plist $agent_plist $hour $minute
plutil -lint -s $agent_plist

launchctl bootout $domain/$label 2>/dev/null || true
launchctl bootstrap $domain $agent_plist
print "Loaded $label: runs daily at $run_time ($agent_plist)"

wake_minutes=$(( (hour * 60 + minute - 5 + 1440) % 1440 ))
cat <<EOF

Next steps (doc/NIGHTLY_BETA.md):
  1. Wake the Mac 5 minutes before the run (needs admin, run it yourself):
       sudo pmset repeat wakeorpoweron MTWRFSU $(printf '%02d:%02d:00' $((wake_minutes / 60)) $((wake_minutes % 60)))
  2. First install only, create the base tag:
       cd $nightly_path/ios && bundle install && bundle exec fastlane nightly_beta bootstrap:true
  3. Check the installed agent without uploading:
       $nightly_path/ios/scripts/nightly/nightly_beta.sh --dry-run
     Or run once now: launchctl kickstart $domain/$label
     Logs:             ~/Library/Logs/KeepNightly/
EOF
