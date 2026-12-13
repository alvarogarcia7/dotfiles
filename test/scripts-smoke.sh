#!/usr/bin/env bash
# Smoke test for the helper scripts installed into ~/bin, and for the shell setup that calls them.
#
# Usage: test/scripts-smoke.sh [BIN_DIR]        (default: $HOME/bin)
#
# Prints one line per check: PASS, FAIL, or SKIP (platform-only, or a dependency is not installed).
# Exits non-zero if any check FAILs. Runs on Linux; written to work on a fresh container.
set -u

BIN="${1:-$HOME/bin}"
export BIN
export GIT_AUTHOR_NAME=Smoke GIT_AUTHOR_EMAIL=smoke@example.com
export GIT_COMMITTER_NAME=Smoke GIT_COMMITTER_EMAIL=smoke@example.com
T="$(mktemp -d)"
export T
trap 'rm -rf "$T"' EXIT

fails=0
report() { # status name detail
  printf '%-5s %-34s %s\n' "$1" "$2" "$3"
  if [ "$1" = FAIL ]; then fails=$((fails + 1)); fi
  return 0
}

# check NAME PATTERN COMMAND: passes if COMMAND exits 0 and its output matches PATTERN (ERE; empty = any).
check() {
  local name="$1" pattern="$2" cmd="$3" out st
  out="$(bash -c "$cmd" 2>&1)"; st=$?
  if [ "$st" -eq 0 ] && { [ -z "$pattern" ] || printf '%s\n' "$out" | grep -qE "$pattern"; }; then
    report PASS "$name" "ok"
  else
    report FAIL "$name" "exit=$st $(printf '%s' "$out" | tail -n 2 | tr '\n' ' ' | cut -c1-120)"
  fi
}

# check_fail NAME PATTERN COMMAND: passes if COMMAND exits non-zero and prints a message matching PATTERN.
check_fail() {
  local name="$1" pattern="$2" cmd="$3" out st
  out="$(bash -c "$cmd" 2>&1)"; st=$?
  if [ "$st" -ne 0 ] && printf '%s\n' "$out" | grep -qE "$pattern"; then
    report PASS "$name" "ok (rejects bad input)"
  else
    report FAIL "$name" "exit=$st $(printf '%s' "$out" | tail -n 2 | tr '\n' ' ' | cut -c1-120)"
  fi
}

skip() { report SKIP "$1" "$2"; }

# syntax NAME FILE: parse-check without running it.
syntax() {
  local name="$1" file="$2" first
  first="$(head -n 1 "$file" 2>/dev/null)"
  case "$first" in
    *zsh*)    zsh -n "$file" 2>/dev/null ;;
    *python*) python3 -m py_compile "$file" 2>/dev/null ;;
    *)        bash -n "$file" 2>/dev/null ;;
  esac
  if [ $? -eq 0 ]; then report PASS "syntax:$name" "parses"; else report FAIL "syntax:$name" "does not parse"; fi
}

mkrepo() { # create a git repo with one commit
  mkdir -p "$1" && git -C "$1" init -q -b main && echo a > "$1/f" && git -C "$1" add f && git -C "$1" commit -q -m first
}
export -f mkrepo

env_clean() { # _env.sh is sourced by zsh; it must not print errors
  local out
  out="$(zsh -c '. "$BIN/_env.sh"; echo "$GIT_AUTHOR_EMAIL"' 2>&1)"
  [ "$out" = "desired_email@domain.com" ]
}
export -f env_clean

echo "== presence: every script installed in $BIN"
expected="_env.sh branch-dates.sh change-git-email.sh commitatdate.sh diff-wrapper.sh
disable_current_nexus disable_nexus dospath enable_current_nexus enable_nexus env2settings.py
git-ps.sh git_apply_delta_seconds_from_git_commit_date.sh keepassx.sh keepassx_internet.sh
keepassx_sha.sh md2pdf.sh mkdirdate netstat.sh pair_with.sh pusher.sh rename-folders.sh
rtorrent.sh setup_mac_computer.sh subl verify_git_email_config.sh
rewrite-git-emails/README.sh rewrite-git-emails/rewrite-authors.sh rewrite-git-emails/verify-authors.sh
rewrite-git-emails/mapping.csv rewrite-git-history/rewrite_history.py"
for name in $expected; do
  if [ -e "$BIN/$name" ]; then report PASS "present:$name" "found"; else report FAIL "present:$name" "missing"; fi
done
for name in $expected; do
  case "$name" in *.csv|_env.sh|*/README.sh) continue ;; esac
  f="$BIN/$name"; [ -e "$f" ] || continue
  if [ -x "$f" ]; then report PASS "exec:$name" "executable"; else report FAIL "exec:$name" "not executable"; fi
done

echo "== syntax"
for name in $expected; do
  f="$BIN/$name"; [ -f "$f" ] || continue
  syntax "$name" "$f"
done

echo "== behaviour"
check mkdirdate "created folder" 'mkdir -p "$T/md" && cd "$T/md" && "$BIN/mkdirdate" proj'
check dospath '^/A/ccc/AA$' '"$BIN/dospath" "\\A\\ccc\\AA"'
check env2settings '"FOO": *"bar"' 'cd "$T" && printf "FOO=bar\n" > .env && "$BIN/env2settings.py" .env -o "$T/s.json" >/dev/null && cat "$T/s.json"'
check rename-folders '2026-02-01' 'mkdir -p "$T/rf/01-02-2026" && cd "$T/rf" && "$BIN/rename-folders.sh"'
check pair_with 'pair_with_' '"$BIN/pair_with.sh"'
check verify-email-match '' 'GIT_AUTHOR_EMAIL=a@x GIT_COMMITTER_EMAIL=a@x "$BIN/verify_git_email_config.sh" a@x'
check_fail verify-email-mismatch '' 'GIT_AUTHOR_EMAIL=a@x GIT_COMMITTER_EMAIL=a@x "$BIN/verify_git_email_config.sh" b@x'
check commitatdate '' 'mkrepo "$T/ca" && cd "$T/ca" && echo b > g && git add g && GIT_DATE_DELTA="2 hours ago" "$BIN/commitatdate.sh" -m two && git log -1 --format=%s | grep -qx two'
check branch-dates 'main' 'mkrepo "$T/bd" && cd "$T/bd" && "$BIN/branch-dates.sh"'
check change-git-email '' 'mkrepo "$T/ce" && cd "$T/ce" && "$BIN/change-git-email.sh"'
check_fail git_apply_delta-usage 'usage' '"$BIN/git_apply_delta_seconds_from_git_commit_date.sh"'
check env-file '' 'env_clean'
check_fail pusher-usage '[Uu]sage|commit' '"$BIN/pusher.sh"'
check netstat '8999' 'python3 -m http.server 8999 --bind 127.0.0.1 >/dev/null 2>&1 & p=$!; sleep 1; "$BIN/netstat.sh"; st=$?; kill $p 2>/dev/null; exit $st'
check nexus-enable-disable '' 'export HOME="$T/nx"; mkdir -p "$HOME/.m2" && touch "$HOME/.m2/settings.xml.disabled" && "$BIN/enable_nexus" && test -f "$HOME/.m2/settings.xml" && "$BIN/disable_nexus" && test -f "$HOME/.m2/settings.xml.disabled"'
check nexus-current-enable-disable '' 'export HOME="$T/nc"; mkdir -p "$HOME/.m2" && touch "$HOME/.m2/settings.xml.disabled" && "$BIN/enable_current_nexus" && test -f "$HOME/.m2/settings.xml" && "$BIN/disable_current_nexus" && test -f "$HOME/.m2/settings.xml.disabled"'
check rewrite-history-help 'usage|[Uu]sage|options' '"$BIN/rewrite-git-history/rewrite_history.py" --help'
check git-alias-workwith 'pair_with_' 'mkrepo "$T/ga" && cd "$T/ga" && git workwith'
check git-alias-branch-dates 'main' 'mkrepo "$T/gb" && cd "$T/gb" && git branch-dates'
check git-alias-commitatdate '' 'mkrepo "$T/gc" && cd "$T/gc" && echo b > g && git add g && GIT_DATE_DELTA="1 hour ago" git commitatdate -m via-alias'

echo "== platform-only and external dependencies"
if [ -x /opt/sublime_text/sublime_text ]; then check subl '' '"$BIN/subl" --version >/dev/null 2>&1; true'; else skip subl "needs Sublime Text in /opt/sublime_text"; fi
skip diff-wrapper "macOS only (DiffMerge.app)"
skip setup_mac_computer "macOS only (Homebrew, Mac apps)"
if command -v keepassxc >/dev/null 2>&1; then skip keepassx "keepassxc installed, but the script syncs a Git-backed kdbx folder: not run here"; else skip keepassx "needs keepassxc (Linux) and a kdbx git folder"; fi
skip keepassx_internet "as keepassx"
skip keepassx_sha "as keepassx"
if command -v docker >/dev/null 2>&1 && docker image inspect markdown-to-pdf >/dev/null 2>&1; then skip md2pdf "functional run not attempted (needs file arg)"; else skip md2pdf "needs docker and the markdown-to-pdf image"; fi
skip rtorrent "functional run starts a container: syntax only"
if command -v git-filter-repo >/dev/null 2>&1; then skip rewrite-authors "functional run not attempted here"; else skip rewrite-authors "needs git-filter-repo"; fi
skip git-ps "functional behaviour is covered by test/git-ps.test.sh (run from the repo)"

echo "== shell setup"
check zsh-startup 'SHELL_OK' 'zsh -i -c "echo SHELL_OK"'
check bash-startup 'BASH_OK' 'bash -i -c "echo BASH_OK"'
check zsh-functions 'ok' 'zsh -i -c "typeset -f cd_to_dir new_date git_rebase_custom >/dev/null && echo ok"'
check fd-available '/' 'bash -i -c "command -v fd"'
check fzf-available '/' 'command -v fzf'
check nvim-version 'NVIM v0\.1[1-9]|NVIM v0\.[2-9][0-9]|NVIM v[1-9]' 'zsh -i -c "nvim --version | head -n 1"'

echo "== coverage"
missing=0
for name in $expected; do [ -e "$BIN/$name" ] || missing=$((missing + 1)); done
if [ "$missing" -eq 0 ]; then report PASS "all-scripts-installed" "$(echo $expected | wc -w) entries"; else report FAIL "all-scripts-installed" "$missing missing"; fi

echo "== result: $fails failure(s)"
[ "$fails" -eq 0 ]
