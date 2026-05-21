#!/bin/bash
set -e

stop_gzweb_if_idle() {
  if [ -S /tmp/supervisor.sock ] && ! pgrep -x gzserver >/dev/null 2>&1; then
    supervisorctl stop gzweb >/dev/null 2>&1 || true
  fi
}

/usr/bin/gzserver "$@" &
gzserver_pid=$!

sleep "${GZWEB_RESTART_DELAY:-2}"
/usr/local/bin/start-gzweb || true

trap 'kill "${gzserver_pid}" 2>/dev/null || true; wait "${gzserver_pid}" 2>/dev/null || true; stop_gzweb_if_idle' INT TERM EXIT
set +e
wait "${gzserver_pid}"
status=$?
set -e
trap - INT TERM EXIT
stop_gzweb_if_idle
exit "${status}"
