#!/bin/sh
set -e

if [ "${COGSTACK_NIFI_MODE:-docker}" = "kubernetes" ]; then
    # Initialize and validate the configuration PVC.
fi

exec /opt/nifi/scripts/start.sh "$@"
