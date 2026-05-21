#!/bin/bash
set -e

if [ -S /tmp/supervisor.sock ]; then
  state="$(supervisorctl status gzweb 2>/dev/null | awk '{print $2}')"
  case "${state}" in
    RUNNING)
      supervisorctl restart gzweb
      ;;
    *)
      supervisorctl start gzweb
      ;;
  esac
fi
