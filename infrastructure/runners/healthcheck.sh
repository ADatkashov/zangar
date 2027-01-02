#!/bin/sh
# Healthy while the runner listener (idle) or a job worker is alive.
pgrep -f 'Runner\.(Listener|Worker)' >/dev/null
