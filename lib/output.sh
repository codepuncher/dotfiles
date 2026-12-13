#!/usr/bin/env bash
# Output helpers for bin/ scripts. shell/init.sh does not load this, so fail() never exits an interactive shell.

TPUT_RESET=''
TEXT_BOLD=''
TEXT_RED=''
TEXT_GREEN=''
TEXT_YELLOW=''
TEXT_BLUE=''
if [[ -t 1 ]] && tput sgr0 &>/dev/null; then
  TPUT_RESET="$(tput sgr0)"
  TEXT_BOLD="$(tput bold)"
  TEXT_RED="$(tput setaf 1)"
  TEXT_GREEN="$(tput setaf 2)"
  TEXT_YELLOW="$(tput setaf 3)"
  TEXT_BLUE="$(tput setaf 4)"
fi

print_error() {
  printf '%sError%s ⛔: %s\n' "${TEXT_RED}${TEXT_BOLD}" "${TPUT_RESET}" "${1}" >&2
}

fail() {
  if [[ -n "${1-}" ]]; then
    print_error "${1}"
  fi
  exit 1
}

warn() {
  echo -e "${TEXT_YELLOW}${TEXT_BOLD}Warning${TPUT_RESET} ⚠️: ${1}" >&2
}

info() {
  echo -e "${TEXT_BLUE}${TEXT_BOLD}Info${TPUT_RESET}${2:+ ${2}}: ${1}"
}

success() {
  echo -e "${TEXT_GREEN}${TEXT_BOLD}Success${TPUT_RESET} ✅: ${1}"
}

STEP_COUNT=0
STEP_TOTAL=0
STEP_LABEL=''

set_step_total() {
  STEP_TOTAL="${1}"
  STEP_COUNT=0
}

# Sets STEP_LABEL instead of printing it, so never call it inside $(...):
# the counter increment would be lost with the subshell.
step_label() {
  STEP_COUNT=$((STEP_COUNT + 1))
  STEP_LABEL="[${STEP_COUNT}/${STEP_TOTAL}] ${1}"
}

step_info() {
  step_label "${1}"
  info "${STEP_LABEL}"
}

progress() {
  if [[ -t 1 ]]; then
    printf '\r\033[2K%s' "${1}"

    return
  fi

  echo "${1}"
}

end_progress() {
  if [[ -t 1 ]]; then
    echo
  fi
}
