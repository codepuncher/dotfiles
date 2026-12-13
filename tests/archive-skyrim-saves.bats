#!/usr/bin/env bash
# shellcheck disable=SC2030,SC2031 # BATS runs each test in a subshell by design

load test_helper

setup() {
	SCRIPT="$(cd "${DOTFILES_DIR}" && pwd)/bin/archive-skyrim-saves"
	ROOT="$(temp_make)"
	SRC="${ROOT}/Saves"
	DST="${ROOT}/Archive"
	mkdir -p "${SRC}/ConversationHistory" "${DST}"
	export XDG_RUNTIME_DIR="${ROOT}"
}

teardown() {
	if [[ -n "${FAKE_GAME_PID:-}" ]]; then
		kill "${FAKE_GAME_PID}" 2>/dev/null || true
	fi
	temp_del "${ROOT}"
}

make_save() {
	local BASE="Save${1}_00000000_0_${3:-ABCD}_Tamriel_000001_${2}_1_1"
	printf 'ess %s' "${BASE}" >"${SRC}/${BASE}.ess"
	printf 'skse %s' "${BASE}" >"${SRC}/${BASE}.skse"
	echo "${BASE}"
}

run_archive() {
	run "${SCRIPT}" --source="${SRC}" --dest="${DST}" --keep=2 "${@}"
}

@test "dry run changes nothing and reports the count" {
	make_save 1 20260101000000
	make_save 2 20260102000000
	make_save 3 20260103000000
	BEFORE="$(ls -lR "${SRC}" "${DST}")"

	run_archive
	assert_success
	assert_output --partial 'Saves to move: 1 (2 files'
	assert_equal "$(ls -lR "${SRC}" "${DST}")" "${BEFORE}"
}

@test "moves all but the newest saves with their .skse and .ess.tmp" {
	OLD="$(make_save 1 20260101000000)"
	touch "${SRC}/${OLD}.ess.tmp"
	MID="$(make_save 2 20260102000000)"
	NEW="$(make_save 3 20260103000000)"

	run_archive --no-dry-run
	assert_success
	assert_output --partial '[1/3] Copying 3 files'
	assert_output --partial 'Checked 3/3 files'
	assert_output --partial '[3/3] Removing 3 files'
	assert_file_exists "${DST}/${OLD}.ess"
	assert_file_exists "${DST}/${OLD}.skse"
	assert_file_exists "${DST}/${OLD}.ess.tmp"
	assert_file_not_exists "${SRC}/${OLD}.ess"
	assert_file_not_exists "${SRC}/${OLD}.skse"
	assert_file_not_exists "${SRC}/${OLD}.ess.tmp"
	assert_file_exists "${SRC}/${MID}.ess"
	assert_file_exists "${SRC}/${NEW}.skse"
	assert_file_not_exists "${DST}/${MID}.ess"
}

@test "leaves files that are not numbered saves alone" {
	make_save 1 20260101000000
	make_save 2 20260102000000
	make_save 3 20260103000000
	touch "${SRC}/funclist.ess" "${SRC}/funclist.ess.txt" "${SRC}/funclist.skse"
	touch "${SRC}/Quicksave0_00000000_0_ABCD_Tamriel_000001_20250101000000_1_1.ess"
	touch "${SRC}/Save9_00000000_0_ABCD_Tamriel_000001_20250101000000_1_1.ess.tmp"
	touch "${SRC}/ConversationHistory/Save1_00000000_0_ABCD_Tamriel_000001_20260101000000_1_1.json"

	run_archive --no-dry-run
	assert_success
	assert_file_exists "${SRC}/funclist.ess"
	assert_file_exists "${SRC}/funclist.ess.txt"
	assert_file_exists "${SRC}/funclist.skse"
	assert_file_exists "${SRC}/Quicksave0_00000000_0_ABCD_Tamriel_000001_20250101000000_1_1.ess"
	assert_file_exists "${SRC}/Save9_00000000_0_ABCD_Tamriel_000001_20250101000000_1_1.ess.tmp"
	assert_file_exists "${SRC}/ConversationHistory/Save1_00000000_0_ABCD_Tamriel_000001_20260101000000_1_1.json"
	assert_equal "$(find "${DST}" -type f | wc -l)" 2
}

@test "sorts by the timestamp in the name, not save number or mtime" {
	OLD="$(make_save 900 20260101000000 OLDCHAR)"
	touch -d '2026-12-01' "${SRC}/${OLD}.ess"
	NEW1="$(make_save 1 20260201000000 NEWCHAR)"
	touch -d '2026-01-01' "${SRC}/${NEW1}.ess"
	NEW2="$(make_save 2 20260202000000 NEWCHAR)"

	run_archive --no-dry-run
	assert_success
	assert_file_exists "${DST}/${OLD}.ess"
	assert_file_exists "${SRC}/${NEW1}.ess"
	assert_file_exists "${SRC}/${NEW2}.ess"
}

@test "removes the source when the archive already has an identical copy" {
	OLD="$(make_save 1 20260101000000)"
	make_save 2 20260102000000
	make_save 3 20260103000000
	cp "${SRC}/${OLD}.ess" "${DST}/"

	run_archive --no-dry-run
	assert_success
	assert_output --partial '1 file(s) are already in the archive'
	assert_file_not_exists "${SRC}/${OLD}.ess"
	assert_file_exists "${DST}/${OLD}.skse"
}

@test "leaves a save in place when the archive has a different file with its name" {
	OLD="$(make_save 1 20260101000000)"
	OLDER="$(make_save 0 20251231000000)"
	make_save 2 20260102000000
	make_save 3 20260103000000
	echo 'other' >"${DST}/${OLD}.skse"

	run_archive --no-dry-run
	assert_failure
	assert_output --partial 'different contents'
	assert_file_exists "${SRC}/${OLD}.ess"
	assert_file_exists "${SRC}/${OLD}.skse"
	assert_file_not_exists "${DST}/${OLD}.ess"
	assert_equal "$(cat "${DST}/${OLD}.skse")" 'other'
	assert_file_exists "${DST}/${OLDER}.ess"
	assert_file_not_exists "${SRC}/${OLDER}.ess"
}

@test "refuses when the archive directory is missing" {
	make_save 1 20260101000000
	make_save 2 20260102000000
	make_save 3 20260103000000

	run "${SCRIPT}" --source="${SRC}" --dest="${ROOT}/missing" --keep=2 --no-dry-run
	assert_failure
	assert_output --partial 'Is the drive mounted?'
	assert_file_not_exists "${ROOT}/missing"
}

@test "skips while SkyrimSE.exe is running" {
	OLD="$(make_save 1 20260101000000)"
	make_save 2 20260102000000
	make_save 3 20260103000000
	bash -c 'exec -a SkyrimSE.exe sleep 30' &
	FAKE_GAME_PID="$!"
	sleep 0.2

	run_archive --no-dry-run
	assert_success
	assert_output --partial 'SkyrimSE.exe is running'
	assert_file_exists "${SRC}/${OLD}.ess"
}

@test "fails on an unknown argument" {
	run_archive --bogus
	assert_failure
	assert_output --partial 'Unknown argument: --bogus'
}

@test "works without TERM" {
	OLD="$(make_save 1 20260101000000)"
	make_save 2 20260102000000
	make_save 3 20260103000000

	run env -u TERM "${SCRIPT}" --source="${SRC}" --dest="${DST}" --keep=2 --no-dry-run
	assert_success
	assert_file_exists "${DST}/${OLD}.ess"
}
