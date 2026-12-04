#!/usr/bin/env bash

alias v='vim'
## Use NVIM instead of VIM if installed
if type nvim >/dev/null 2>&1; then
	alias vim='nvim'
fi
## Ensure full path is created
alias mkdir='mkdir -p'
## Ensure coloured output on ls
if is_linux; then
	alias ls='ls --color -F'
elif is_macos; then
	alias ls='ls -GF'
fi
alias ll='ls -lhiF'
alias lla='ls -lAhiF'
if is_linux; then
	alias open='xdg-open'
fi
alias ducks='du -cks * | sort -rn | head'
alias whatsmyip='curl -s https://api.ipify.org; echo'
alias show_path='echo ${PATH} | tr -s ":" "\n"'
alias generate_string='openssl rand -base64 500 | tr -dc "a-zA-Z0-9" | fold -w 128 | head -n 1'
alias generate_password='openssl rand -base64 24'
alias clear_dns_cache='sudo killall -HUP mDNSResponder'
alias find_bad_words='curl --silent http://www.bannedwordlist.com/lists/swearWords.txt > /tmp/badwords && rg --word-regexp --file=/tmp/badwords'
alias rg_ip_address='rg "(?:[0-9]{1,3}\.){3}[0-9]{1,3}" --only-matching'
