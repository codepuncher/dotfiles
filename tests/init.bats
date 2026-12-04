#!/usr/bin/env bash
# Tests for the shell loader (shell/init.sh).
# shellcheck disable=SC2030,SC2031 # BATS runs each test in a subshell by design

load test_helper

setup() {
	TEST_HOME="$(temp_make)"
	ln -s "$(cd "${DOTFILES_DIR}" && pwd)" "${TEST_HOME}/.dotfiles"
	export HOME="${TEST_HOME}"
}

@test "init.sh loads the os helpers through a symlinked HOME" {
	# shellcheck source=/dev/null
	source "${HOME}/.dotfiles/shell/init.sh"

	run type -t is_wsl is_linux is_macos
	assert_success
	assert_output --partial 'function'
}

@test "init.sh loads the aliases and functions" {
	# shellcheck source=/dev/null
	source "${HOME}/.dotfiles/shell/init.sh"

	run type -t gh_check_merge
	assert_output 'function'

	run alias gs
	assert_success

	run type -t project_open
	assert_output 'function'
}

@test "init.sh can be sourced twice" {
	# shellcheck source=/dev/null
	source "${HOME}/.dotfiles/shell/init.sh"
	# shellcheck source=/dev/null
	run source "${HOME}/.dotfiles/shell/init.sh"
	assert_success
}

@test "is_linux and is_macos follow OSTYPE" {
	# shellcheck source=/dev/null
	source "${HOME}/.dotfiles/shell/init.sh"

	OSTYPE='linux-gnu'
	run is_linux
	assert_success
	run is_macos
	assert_failure

	OSTYPE='darwin23'
	run is_macos
	assert_success
	run is_linux
	assert_failure
}
