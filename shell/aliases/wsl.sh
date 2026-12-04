#!/usr/bin/env bash

if is_wsl; then
	alias ssh='ssh.exe'
	alias ssh-add='ssh-add.exe'
	alias ssh-keygen='ssh-keygen.exe'
fi
alias op='op.exe'
