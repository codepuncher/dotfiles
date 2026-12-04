#!/usr/bin/env bash

alias g='git'
alias ga='g add'
alias gaa='ga -A'
alias gb='g branch'
alias gc='g commit'
alias gcl='g clone'
alias gco='g checkout'
alias gd='g diff'
alias gf='g fetch -vp --all'
alias gl='g log'
alias gm='g merge'
alias gp='g push'
alias gr='g reset'
alias gs='g status -sb'
if is_linux; then
	alias git_copy_branch='gb --show-current | xclip -selection c'
elif is_macos; then
	alias git_copy_branch='gb --show-current | pbcopy'
fi
alias gcb='git_copy_branch'
# shellcheck disable=SC2154
alias git_set_missing_end_of_file='git ls-files -z | while IFS= read -rd "" f; do tail -c1 < "${f}" | read -r _ || echo >> "${f}"; done'
alias git-get-default-branch='REF="$(git symbolic-ref refs/remotes/origin/HEAD)" && echo "${REF##*/}"'
alias gfrh='gf --all --prune && gr --hard "@{u}"'
