#!/bin/bash
set -e

# Ensure ROS environment is set up
source "/opt/ros/${ROS_DISTRO}/setup.bash"

TTYD_LOG_DIR="${HOME:-/home/dockeruser}/logs"
mkdir -p "${TTYD_LOG_DIR}"

# Start ttyd for different ports in the background with logging
ttyd -i 0.0.0.0 -p 8080 -u "$(id -u)" -g "$(id -g)" -T xterm-256color -W bash &> "${TTYD_LOG_DIR}/ttyd-8080.log" &
ttyd -i 0.0.0.0 -p 8081 -u "$(id -u)" -g "$(id -g)" -T xterm-256color -W bash &> "${TTYD_LOG_DIR}/ttyd-8081.log" &
ttyd -i 0.0.0.0 -p 8082 -u "$(id -u)" -g "$(id -g)" -T xterm-256color -W bash &> "${TTYD_LOG_DIR}/ttyd-8082.log" &
ttyd -i 0.0.0.0 -p 8083 -u "$(id -u)" -g "$(id -g)" -T xterm-256color -W bash &> "${TTYD_LOG_DIR}/ttyd-8083.log" &
node /opt/monaco-web/server.js &> "${TTYD_LOG_DIR}/monaco.log" &

# Optionally execute a command passed to the script
exec "$@"
