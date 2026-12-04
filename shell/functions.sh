#!/usr/bin/env bash

# Git
function gbn() {
	gco -b "${1:-$(date +%F)}"
}
function gbr() {
	gb -m "${1:-$(date +%F)}"
}
function gh_repo_list() {
	if [ -z "${1}" ]; then
		echo 'Please specify a repo prefix (e.g. "bedrock")'
		return
	fi
	gh repo list ItinerisLtd --visibility=private --no-archived --source --limit 400 --json name --jq ". | values[] | select(.name | endswith(\"${1}\")) | values[]"
}
function gp_create_pr {
	BASE=$(git-get-default-branch)
	SHOULD_FILL=false
	TEMPLATE=''
	for i in "${@}"; do
		case "${i}" in
		--base=*)
			BASE="${i#*=}"
			shift
			;;
		--fill)
			SHOULD_FILL=true
			shift
			;;
		--template=*)
			TEMPLATE="${i#*=}"
			shift
			;;
		esac
	done

	if [[ "${SHOULD_FILL}" != true ]] && [[ -z "${TEMPLATE}" ]]; then
		TEMPLATE='WEB_BUILD.md'
		TITLE=$(gb --show-current)
	fi
	if [[ "${SHOULD_FILL}" == true ]] && [[ -n "${TEMPLATE}" ]]; then
		echo 'Cannot --fill and use --template.'
		return 1
	fi

	if ! gp -u origin HEAD; then
		return 1
	fi

	if [[ -n "${TEMPLATE}" ]]; then
		gh pr create --base "${BASE}" --template="${TEMPLATE}" --title="${TITLE}"
	elif [[ "${SHOULD_FILL}" == true ]]; then
		gh pr create --base "${BASE}" --fill
	fi

	sleep 5 && gh pr view -w
}
unalias gh_check_merge 2>/dev/null || true
# Watches checks, then merges. With --wait, a merge blocked on approval is retried every 15s.
# A failed check, a conflict or a closed PR is final and is never retried.
gh_check_merge() {
	local ALLOWED MERGE_FLAG ARG REPO_NAME='' MERGE_STATUS PR_STATE
	local -a CHECKS_ARGS=() REST_ARGS=()
	local TAKE_NEXT=false IS_WAITING=false

	for ARG in "$@"; do
		if [[ "${ARG}" == '--wait' ]]; then
			IS_WAITING=true
			continue
		fi
		REST_ARGS+=("${ARG}")
	done
	set -- "${REST_ARGS[@]}"

	# gh pr checks accepts only the PR selector and --repo, so forward just those.
	# The selector is the leading non-flag argument, as in gh pr merge.
	[[ $# -gt 0 && "${1}" != -* ]] && CHECKS_ARGS+=("${1}")
	for ARG in "$@"; do
		if [[ "${TAKE_NEXT}" == true ]]; then
			REPO_NAME="${ARG}"
			TAKE_NEXT=false
			continue
		fi
		case "${ARG}" in
		-R | --repo) TAKE_NEXT=true ;;
		--repo=*) REPO_NAME="${ARG#--repo=}" ;;
		-R?*) REPO_NAME="${ARG#-R}" ;;
		esac
	done
	[[ -n "${REPO_NAME}" ]] && CHECKS_ARGS+=(--repo "${REPO_NAME}")

	if ! ALLOWED="$(gh repo view ${REPO_NAME:+"${REPO_NAME}"} --json mergeCommitAllowed,squashMergeAllowed,rebaseMergeAllowed --jq '[.mergeCommitAllowed, .squashMergeAllowed, .rebaseMergeAllowed] | map(tostring) | join(" ")')"; then
		echo 'Could not read the repository merge settings.' >&2
		return 1
	fi

	case "${ALLOWED}" in
	true\ *) MERGE_FLAG='-m' ;;
	false\ true\ *) MERGE_FLAG='-s' ;;
	false\ false\ true)
		MERGE_FLAG='-r'
		echo 'Only rebase merging is allowed; GitHub will not sign the rebased commits.' >&2
		;;
	*)
		echo 'The repository allows no merge method.' >&2
		return 1
		;;
	esac

	while true; do
		gh pr checks --watch --interval 2 "${CHECKS_ARGS[@]}" || return 1
		gh pr merge "${MERGE_FLAG}" -d "$@" && return 0
		MERGE_STATUS=$?
		[[ "${IS_WAITING}" == true ]] || return "${MERGE_STATUS}"
		((MERGE_STATUS >= 130)) && return "${MERGE_STATUS}"

		PR_STATE="$(gh pr view "${CHECKS_ARGS[@]}" --json state,reviewDecision,mergeStateStatus --jq '[.state, .reviewDecision, .mergeStateStatus] | join(" ")')" || return "${MERGE_STATUS}"
		case "${PR_STATE}" in
		MERGED\ *) return 0 ;;
		OPEN\ REVIEW_REQUIRED\ BLOCKED | OPEN\ \ BLOCKED | OPEN\ *\ UNKNOWN) ;;
		*) return "${MERGE_STATUS}" ;;
		esac

		echo 'Merge blocked, waiting for approval, retrying in 15s (Ctrl-C to stop)' >&2
		sleep 15
	done
}

crc() {
	PACKAGE="${1}"
	if [ -z "${PACKAGE}" ]; then
		echo 'No package provided'
		return 1
	fi

	if ! [[ "${PACKAGE}" =~ (.*)\/(.*) ]]; then
		echo "${PACKAGE} does not match vendor/package syntax"
		return 1
	fi

	MESSAGE="cr ${PACKAGE}"
	if [ -n "${2}" ]; then
		MESSAGE="${2}"
	fi

	cr "${PACKAGE}" && ga composer.* && gc -m "${MESSAGE}"
}
crmc() {
	PACKAGE="${1}"
	if [ -z "${PACKAGE}" ]; then
		echo 'No package provided'
		return 1
	fi

	if ! [[ "${PACKAGE}" =~ (.*)\/(.*) ]]; then
		echo "${PACKAGE} does not match vendor/package syntax"
		return 1
	fi

	MESSAGE="crm ${PACKAGE}"
	if [ -n "${2}" ]; then
		MESSAGE="${2}"
	fi

	crm "${PACKAGE}" && ga composer.* && gc -m "${MESSAGE}"
}

# Project navigation
_project_open_root() {
	printf '%s\n' "${PROJECT_OPEN_ROOT:-${HOME}/Code}"
}

_project_open_scan() {
	local root
	root="$(_project_open_root)"
	{
		# Direct repos: root/cat/proj/.git
		find "${root}" -mindepth 3 -maxdepth 3 -name '.git' 2>/dev/null |
			sed 's#/\.git$##'
		# Nested repos: root/cat/proj/sub/.git → root/cat/proj
		# Handles WordPress projects where bedrock/trellis hold the .git instead.
		# Submodules at depth 5+ are still excluded.
		find "${root}" -mindepth 4 -maxdepth 4 -name '.git' 2>/dev/null |
			sed 's#/[^/]*/\.git$##'
		# Plain WordPress installs with no project-level repo (only the theme is
		# versioned): root/cat/proj/site/wp-config.php → root/cat/proj
		find "${root}" -mindepth 4 -maxdepth 4 -type f -path '*/site/wp-config.php' 2>/dev/null |
			sed 's#/site/wp-config\.php$##'
	} | LC_ALL=C sort -u
}

_project_open_cache_file() {
	# Key the cache by a hash of the root so a different PROJECT_OPEN_ROOT never
	# reads a stale cache. Hashing (not char substitution) avoids path collisions;
	# trailing slashes are stripped so "/x" and "/x/" share one cache.
	local root key
	root="$(_project_open_root)"
	root="${root%/}"
	key="$(printf '%s' "${root}" | cksum | cut -d' ' -f1)"
	printf '%s\n' "${XDG_CACHE_HOME:-${HOME}/.cache}/project_open/projects-${key}"
}

_project_open_build_cache() {
	local cache dir tmp root
	root="$(_project_open_root)"
	[[ -d "${root}" ]] || return 1
	cache="$(_project_open_cache_file)"
	[[ -f "${cache}" ]] && return 0

	dir="${cache%/*}"
	mkdir -p "${dir}" 2>/dev/null || return 1
	tmp="$(mktemp "${dir}/projects.XXXXXX")" || return 1
	if _project_open_scan >"${tmp}" && mv -f "${tmp}" "${cache}"; then
		return 0
	fi
	rm -f "${tmp}"
	return 1
}

_project_open_read_cache() {
	local cache line
	cache="$(_project_open_cache_file)"
	[[ -f "${cache}" ]] || return 0
	while IFS= read -r line || [[ -n "${line}" ]]; do
		printf '%s\n' "${line}"
	done < "${cache}"
}

po_refresh() {
	local cache
	cache="$(_project_open_cache_file)"
	rm -f "${cache}"
	_project_open_build_cache
}

_project_open_resolve() {
	local name="${1}" cache_only="${2}" cache line tmp
	[[ -n "${name}" ]] || return 1
	cache="$(_project_open_cache_file)"
	if [[ -f "${cache}" ]]; then
		while IFS= read -r line || [[ -n "${line}" ]]; do
			[[ "${line##*/}" == "${name}" ]] && { printf '%s\n' "${line}"; return 0; }
		done < "${cache}"
	fi
	[[ -n "${cache_only}" ]] && return 1
	tmp="$(mktemp "${TMPDIR:-/tmp}/project_open_scan.XXXXXX")" || return 1
	_project_open_scan >"${tmp}"
	# shellcheck disable=SC2094
	while IFS= read -r line || [[ -n "${line}" ]]; do
		[[ "${line##*/}" == "${name}" ]] && { printf '%s\n' "${line}"; rm -f "${tmp}"; return 0; }
	done < "${tmp}"
	rm -f "${tmp}"
	return 1
}

project_open() {
	CODE_PATH="$(_project_open_root)"

	if [ -z "${1}" ]; then
		NEW_PATH="${CODE_PATH}"

		tmux setw automatic-rename
	else
		NEW_PATH="$(_project_open_resolve "${1}")"
		if [ -z "${NEW_PATH}" ]; then
			printf 'No project named %s under %s\n' "${1}" "${CODE_PATH}" >&2
			return 1
		fi
		tmux rename-window "${1}"
	fi

	if [ -n "${2}" ]; then
		# shellcheck disable=SC2164
		cd "${NEW_PATH}/${2}"
		return
	fi

	if [[ -d "${NEW_PATH}/bedrock" ]]; then
		NEW_PATH="${NEW_PATH}/bedrock"
	elif [[ -d "${NEW_PATH}/site" ]]; then
		NEW_PATH="${NEW_PATH}/site"
	fi

	# shellcheck disable=SC2164
	cd "${NEW_PATH}"
}

_project_open_projects() {
	local proj
	_project_open_read_cache | while IFS= read -r proj; do
		printf '%s\n' "${proj##*/}"
	done
}

_project_open_targets() {
	local name="${1}" project_path target_dir
	[[ -n "${name}" ]] || return 0
	project_path="$(_project_open_resolve "${name}" cache_only)"
	[[ -n "${project_path}" ]] || return 0
	find "${project_path}" -mindepth 1 -maxdepth 1 -type d -not -name '.*' 2>/dev/null |
		while IFS= read -r target_dir; do
			printf '%s\n' "${target_dir##*/}"
		done |
		LC_ALL=C sort
}

_project_open_complete_bash() {
	local current previous candidate
	current="${COMP_WORDS[COMP_CWORD]}"
	COMPREPLY=()

	if (( COMP_CWORD == 1 )); then
		while IFS= read -r candidate; do
			[[ "${candidate}" == "${current}"* ]] && COMPREPLY+=("${candidate}")
		done < <(_project_open_projects)
		return 0
	fi

	if (( COMP_CWORD == 2 )); then
		previous="${COMP_WORDS[COMP_CWORD-1]}"
		while IFS= read -r candidate; do
			[[ "${candidate}" == "${current}"* ]] && COMPREPLY+=("${candidate}")
		done < <(_project_open_targets "${previous}")
		return 0
	fi

	return 0
}

if [[ -n "${BASH_VERSION:-}" ]]; then
	complete -F _project_open_complete_bash project_open
	complete -F _project_open_complete_bash po
	if [[ $- == *i* ]]; then
		( _project_open_build_cache & ) >/dev/null 2>&1
	fi
fi

if [[ -n "${ZSH_VERSION:-}" ]]; then
	# Completion is registered the canonical way via an autoloaded #compdef
	# function on $fpath (shell/completions/_project_open). Here we only kick
	# off the async cache build; eval defers the zsh-only `&!` past bash parsing.
	if [[ -o interactive ]]; then
		eval '_project_open_build_cache >/dev/null 2>&1 &!'
	fi
fi

project_edit() {
	WP_PATH="${HOME}/Code/wordpress"

	if [ -z "${1}" ]; then
		echo 'No project specified.' >&2
		return 1
	fi

	NEW_PATH="${WP_PATH}/${1}"
	if [[ -d "${NEW_PATH}/bedrock" ]]; then
		NEW_PATH="${NEW_PATH}/bedrock"
	elif [[ -d "${NEW_PATH}/site" ]]; then
		NEW_PATH="${NEW_PATH}/site"
	else
		echo 'Project is missing bedrock/site directory' >&2
		return 1
	fi

	cd "${NEW_PATH}" && tmux_layout dev || return
}

valet() {
  if [ ! -f /usr/local/bin/valet ]; then
    COMPOSER_BIN_PATH="$(composer config -g home)/vendor/bin"
    if [ -f "${COMPOSER_BIN_PATH}/valet" ]; then
      "${COMPOSER_BIN_PATH}/valet" "${@}"
    else
      echo 'Valet is not installed. Please re-run setup.sh'
    fi

    return
  fi

	case "${1}" in
	open)
		ARGS=("open")
		if [[ -n "${2}" ]]; then
			ARGS+=("${2}")
		else
			DIRNAME="$(dirname "${PWD}")"
			CURRDIRNAME="$(basename "${PWD}")"
			if [[ bedrock == "${CURRDIRNAME}" ]]; then
				BASENAME="$(basename "${DIRNAME}")"
				ARGS+=("${BASENAME}")
			fi
		fi
		;;
	*)
		ARGS=("${@}")
		;;
	esac

	/usr/local/bin/valet "${ARGS[@]}"
}

# Tmux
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

# vim: set filetype=bash :
