#!/usr/bin/env bash
# shellcheck shell=bash
# Loads the shell libraries, aliases and functions. Sourced by zshrc and bashrc.

if [[ -n "${DOTFILES_IS_SHELL_LOADED:-}" ]]; then
	return 0
fi

if [[ -n "${ZSH_VERSION:-}" ]]; then
	eval 'DOTFILES_SHELL_SOURCE="${(%):-%x}"'
else
	DOTFILES_SHELL_SOURCE="${BASH_SOURCE[0]}"
fi
DOTFILES_SHELL_DIR="$(dirname "$(readlink -f "${DOTFILES_SHELL_SOURCE}")")"

for DOTFILES_SHELL_FILE in "${DOTFILES_SHELL_DIR}"/lib/*.sh; do
	# shellcheck source=/dev/null
	source "${DOTFILES_SHELL_FILE}"
done

# Aliases load before functions: both shells expand aliases when a function body is parsed.
for DOTFILES_SHELL_FILE in "${DOTFILES_SHELL_DIR}"/aliases/*.sh; do
	# shellcheck source=/dev/null
	source "${DOTFILES_SHELL_FILE}"
done

for DOTFILES_SHELL_FILE in "${DOTFILES_SHELL_DIR}"/functions/*.sh; do
	# shellcheck source=/dev/null
	source "${DOTFILES_SHELL_FILE}"
done

DOTFILES_IS_SHELL_LOADED=1
unset DOTFILES_SHELL_SOURCE DOTFILES_SHELL_FILE
