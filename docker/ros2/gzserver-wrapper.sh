#!/bin/bash
set -e

/usr/bin/gzserver "$@" &
gzserver_pid=$!

sleep "${GZWEB_RESTART_DELAY:-2}"
/usr/local/bin/start-gzweb || true

trap 'kill "${gzserver_pid}" 2>/dev/null || true' INT TERM
wait "${gzserver_pid}"
