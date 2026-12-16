#!/bin/bash
# Explicit runtime selection for staged workers. Does not install or replace files.
set -eu

: "${SW_RUNTIME_PREFIX:?Set the absolute path of the validated Python environment}"
: "${SW_ENGINE_ROOT:?Set the absolute path of the validated ShapeWorks installation}"
: "${SW_PROJECT_ROOT:?Set the absolute path of the Cloud checkout}"

for directory in "$SW_RUNTIME_PREFIX" "$SW_ENGINE_ROOT" "$SW_PROJECT_ROOT"; do
    case "$directory" in
        /*) ;;
        *) echo 'Worker runtime paths must be absolute' >&2; exit 2 ;;
    esac
done
test -x "$SW_RUNTIME_PREFIX/bin/celery"
test -x "$SW_ENGINE_ROOT/bin/shapeworks"
test -f "$SW_PROJECT_ROOT/shapeworks_cloud/celery.py"

export PATH="$SW_RUNTIME_PREFIX/bin:$SW_ENGINE_ROOT/bin:$PATH"
export PYTHONPATH="$SW_PROJECT_ROOT:$SW_PROJECT_ROOT/swcc${PYTHONPATH:+:$PYTHONPATH}"
cd "$SW_PROJECT_ROOT"
exec "$SW_RUNTIME_PREFIX/bin/celery" "$@"
