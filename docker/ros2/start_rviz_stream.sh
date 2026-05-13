#!/bin/bash
set -e

LOG_DIR="${HOME:-/home/dockeruser}/logs"
mkdir -p "${LOG_DIR}"

export NO_AT_BRIDGE=1
unset WAYLAND_DISPLAY
unset XDG_RUNTIME_DIR

if ! pgrep -u "$(id -u)" -f "Xvfb :98" >/dev/null 2>&1; then
  Xvfb :98 -screen 0 1280x800x24 -ac +extension GLX +render -noreset > "${LOG_DIR}/rviz-xvfb.log" 2>&1 &
  sleep 1
fi

if ! pgrep -u "$(id -u)" -x openbox >/dev/null 2>&1; then
  env DISPLAY=:98 openbox --sm-disable > "${LOG_DIR}/rviz-openbox.log" 2>&1 &
fi

if ! pgrep -u "$(id -u)" -f "x11vnc.*:98.*5901" >/dev/null 2>&1; then
  x11vnc -display :98 -forever -shared -nopw -rfbport 5901 > "${LOG_DIR}/rviz-x11vnc.log" 2>&1 &
fi

if ! pgrep -u "$(id -u)" -f "websockify --web=/opt/rviz-novnc 6090 localhost:5901" >/dev/null 2>&1; then
  websockify --web=/opt/rviz-novnc 6090 localhost:5901 > "${LOG_DIR}/rviz-novnc.log" 2>&1 &
fi
