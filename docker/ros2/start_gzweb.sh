#!/bin/bash
set -e

if [ -S /tmp/supervisor.sock ]; then
  supervisorctl restart gzweb
fi
