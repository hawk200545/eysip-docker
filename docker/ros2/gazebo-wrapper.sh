#!/bin/bash
set -e

/usr/local/bin/start-gzweb
exec /usr/bin/gazebo "$@"
