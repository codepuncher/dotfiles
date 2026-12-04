#!/usr/bin/env bash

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
