#!/bin/bash
set -e

LOG_DIR="${HOME:-/home/dockeruser}/logs"
mkdir -p "${LOG_DIR}"

if pgrep -u "$(id -u)" -f "node ./server.js 6080" >/dev/null 2>&1; then
  exit 0
fi

cd /opt/gzweb
npm start -p 6080 > "${LOG_DIR}/gzweb.log" 2>&1 &
