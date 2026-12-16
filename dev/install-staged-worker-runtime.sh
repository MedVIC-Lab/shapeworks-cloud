#!/bin/bash
# Rehearsal only: never replace /opt/conda, /opt/shapeworks or production Celery.
set -euo pipefail
stage=/mnt/shapeworks-rehearsal
mountpoint -q "$stage" || { echo 'Dedicated rehearsal disk must be mounted' >&2; exit 2; }
test "$(id -u)" -ne 0 || { echo 'Run as the rehearsal disk owner, not root' >&2; exit 2; }
test -f "$stage/source/dev/worker-runtime-constraints.txt"
test ! -e "$stage/miniconda"
test ! -e "$stage/engine"
available=$(df -Pk "$stage" | awk 'NR==2 {print $4}')
test "$available" -ge 15728640 || { echo 'Need at least 15 GiB free on test disk' >&2; exit 2; }
mkdir -p "$stage/home" "$stage/tmp" "$stage/pkgs"
export HOME="$stage/home" TMPDIR="$stage/tmp"
export CONDA_PKGS_DIRS="$stage/pkgs"
export PIP_NO_CACHE_DIR=1
export PIP_CONSTRAINT="$stage/source/dev/worker-runtime-constraints.txt"
curl --fail --location --retry 3 --max-time 300 \
    https://repo.anaconda.com/miniconda/Miniconda3-latest-Linux-x86_64.sh \
    --output "$stage/tmp/miniconda.sh"
bash "$stage/tmp/miniconda.sh" -b -p "$stage/miniconda"
curl --fail --location --retry 3 --max-time 300 \
    https://github.com/SCIInstitute/ShapeWorks/releases/download/v6.7.0/ShapeWorks-v6.7.0-linux.tar.gz \
    --output "$stage/tmp/shapeworks.tgz"
echo "80cc1609dfac3cf18a3931ad340fe0630939f94501e3b7b8aeab063fc2df5737  $stage/tmp/shapeworks.tgz" | sha256sum --check -
mkdir "$stage/engine"
tar -xzf "$stage/tmp/shapeworks.tgz" -C "$stage/engine" --strip-components 1
# These are the two temporary downloads created above, not installed software.
rm "$stage/tmp/shapeworks.tgz" "$stage/tmp/miniconda.sh"
export PATH="$stage/miniconda/bin:$PATH"
# Upstream activation scripts are not nounset-safe.
set +u
source "$stage/miniconda/etc/profile.d/conda.sh"
cd "$stage/engine"
source install_shapeworks.sh --user rehearsal-6.7.0
set -u
runtime="$stage/miniconda/envs/rehearsal-6.7.0"
"$runtime/bin/python" "$stage/source/dev/repair-itk-wheel-metadata.py"
"$runtime/bin/python" -m pip install --no-cache-dir \
    -c "$stage/source/dev/worker-runtime-constraints.txt" \
    'pip==24.3.1' 'click==8.2.1' "$stage/source[dev]" "$stage/source/swcc"
"$runtime/bin/python" -m pip check
"$runtime/bin/python" -c 'import shapeworks, DeepSSMUtils, torch; print("torch", torch.__version__, "CUDA", torch.cuda.is_available()); assert torch.cuda.is_available(), "GPU rehearsal must not silently use CPU"'
"$stage/engine/bin/shapeworks" --version
echo 'PASS staged runtime installation; service startup and full workflow are separate checks'
