#!/bin/bash
# Roll back only the deployment-owned changes; preserve all engine/data copies.
# Leaves the worker stopped. Starting it is a separate deliberate action.
set -euo pipefail
test "$(id -u)" -eq 0
case "${1:-}" in cpu|gpu) ;; *) exit 2 ;; esac
backup=/var/lib/shapeworks-rollback/deploy-20261216
override=/etc/systemd/system/celery.service.d/67-shapeworks.conf
test -f "$backup/celery.service"
cmp /etc/systemd/system/celery.service "$backup/celery.service"
test -f "$override"
test ! -L "$override"
disabled="$backup/67-shapeworks.conf.disabled.$(date +%s%N)"
test ! -e "$disabled"
systemctl stop celery.service
test "$(systemctl show celery.service --property MainPID --value)" = 0
if [ "$1" = cpu ] && [ -f "$backup/swcc-project.py" ]; then
    # Restore the separately documented live client-filter repair as well.
    cp -p "$backup/swcc-project.py" /home/ubuntu/celery_project/swcc/swcc/models/project.py
fi
mv "$override" "$disabled"
bash /usr/local/libexec/switch-worker-engine.sh rollback "$1"
systemctl daemon-reload
echo 'Original engine and service settings restored; worker remains stopped.'
echo 'The retained GPU disk mount is harmless and intentionally left available.'
