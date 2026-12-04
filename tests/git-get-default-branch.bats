#!/usr/bin/env bash
# Tests for bin/git-get-default-branch.
# shellcheck disable=SC2030,SC2031 # BATS runs each test in a subshell by design

load test_helper

setup() {
	SCRIPT="$(cd "${DOTFILES_DIR}" && pwd)/bin/git-get-default-branch"
	ROOT="$(temp_make)"

	git init --quiet --bare --initial-branch=main "${ROOT}/origin.git"
	git init --quiet --initial-branch=main "${ROOT}/work"
	cd "${ROOT}/work"
	git -c commit.gpgsign=false -c user.name=Test -c user.email=test@example.com commit --quiet --allow-empty --message='init'
	git remote add origin "${ROOT}/origin.git"
	git push --quiet origin main
}

teardown() {
	temp_del "${ROOT}"
}

@test "prints the branch origin/HEAD points at" {
	git remote set-head origin main

	run "${SCRIPT}"
	assert_success
	assert_output 'main'
}

@test "fails when origin/HEAD is not set" {
	run "${SCRIPT}"
	assert_failure
}
