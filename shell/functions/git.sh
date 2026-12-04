#!/usr/bin/env bash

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
