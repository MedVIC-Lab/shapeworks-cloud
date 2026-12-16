#!/bin/bash
# Reversible switch for the two existing Cloud workers. Never deletes an engine.
# Installation/checksum validation is a separate prerequisite.
set -euo pipefail
test "$(id -u)" -eq 0
test "$(systemctl show celery.service --property MainPID --value)" = 0
live=/opt/shapeworks
previous=/opt/shapeworks-before-6.7.0
case "${2:-}" in
  cpu) candidate=/opt/shapeworks-6.7.0 ;;
  gpu) candidate=/mnt/shapeworks-rehearsal/engine
       mountpoint -q /mnt/shapeworks-rehearsal ;;
  *) echo 'Usage: switch-worker-engine.sh activate|rollback cpu|gpu' >&2; exit 2 ;;
esac
case "${1:-}" in
  activate)
    test "$("$candidate/bin/shapeworks" --version)" = 'ShapeWorks Version 6.7.0'
    if test -L "$live"; then
      test "$(readlink "$live")" = "$candidate"
      test -d "$previous"
      echo 'Already selected 6.7.0; previous installation retained'
      exit 0
    fi
    test -d "$live"
    test ! -e "$previous"
    test ! -L "$previous"
    mv "$live" "$previous"
    if ! ln -s "$candidate" "$live"; then
      mv "$previous" "$live"
      exit 1
    fi
    if ! "$live/bin/shapeworks" --version; then
      unlink "$live"
      mv "$previous" "$live"
      exit 1
    fi
    ;;
  rollback)
    test -L "$live"
    test "$(readlink "$live")" = "$candidate"
    test -d "$previous"
    test ! -L "$previous"
    unlink "$live"
    mv "$previous" "$live"
    "$live/bin/shapeworks" --version
    ;;
  *) echo 'Expected activate or rollback' >&2; exit 2 ;;
esac
