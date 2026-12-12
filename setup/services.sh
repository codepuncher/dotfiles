#!/usr/bin/env bash

setup_arch_services() {
  SERVICES=(
    nginx
    mariadb
    php-fpm
  )

  sudo systemctl start "${SERVICES[@]}"
  sudo systemctl enable "${SERVICES[@]}"
}

setup_mysql() {
  # shellcheck disable=2016
  echo 'Running `mysql_secure_installation`'
  sudo mysql_secure_installation

  echo -e 'Creating wp mysql user'
  sudo mysql -e "CREATE USER IF NOT EXISTS 'wp'@'localhost' IDENTIFIED BY 'wp'"
  sudo mysql -e "GRANT ALL PRIVILEGES ON *.* TO 'wp'@'localhost' WITH GRANT OPTION"
  sudo mysql -e "FLUSH PRIVILEGES"
}

post_setup_arch_services() {
  section_start 'Post setup arch services'

  setup_mysql
}

post_setup_wsl_services() {
  setup_mysql
}

setup_tv_wake() {
  section_start 'Setting up TV wake service'

  arch_install socat curl jq || return 1
  sudo install -m 755 "${SCRIPT_PATH}/bin/tv-wake" /usr/local/bin/tv-wake || return 1
  sudo install -m 644 "${SCRIPT_PATH}/systemd/tv-wake.service" /etc/systemd/system/tv-wake.service || return 1
  sudo systemctl daemon-reload || return 1

  if [ ! -e /etc/tv-wake.conf ]; then
    sudo install -m 600 "${SCRIPT_PATH}/systemd/tv-wake.conf.example" /etc/tv-wake.conf || return 1
  fi

  if ! sudo grep -qE "^TV_MAC=[\"']?([0-9A-Fa-f]{2}:){5}[0-9A-Fa-f]{2}[\"']?[[:space:]]*\$" /etc/tv-wake.conf; then
    echo 'Set TV_MAC, TV_HOST and TV_TOKEN (from: tv-wake --pair <tv-ip>) in /etc/tv-wake.conf, then run: sudo systemctl enable tv-wake.service'

    return
  fi

  sudo systemctl enable tv-wake.service
}
