#!/usr/bin/env bash

tmux_layout() {
	if [[ -z "${TMUX}" ]]; then
		echo 'You need to be in a Tmux session.' >&2
		return 1
	fi
	layout_file="${HOME}/.dotfiles/tmux/layouts/${1}.sh"
	if [[ ! -f "${layout_file}" ]]; then
		echo 'Please specify a valid layout file'
		return
	fi

	cwd=$(pwd)
	if [[ -d "${2}" ]]; then
		working_dir="${2}"
	else
		working_dir="${cwd}"
	fi

	cd "${working_dir}" && "${layout_file}" && cd "${cwd}" || exit
}
