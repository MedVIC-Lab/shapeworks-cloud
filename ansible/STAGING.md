# Isolated worker service rehearsal

## Existing-host deployment and current limits

The existing CPU/GPU workers were switched to 6.7.0 with the original engines
preserved. A live browser test passed Groom, Optimize and Analyze and reopened
saved results. This does not certify a clean-machine deployment or the complete
live DeepSSM workflow. The legacy `playbook.yml` still replaces the live engine
and copies libraries globally: do not invoke it on the upgraded hosts. Its
automatic worker workflow is temporarily disabled with Luke's approval, and
the legacy playbook now refuses to run. Re-enable only after the replacement
deployment is validated. Heroku/frontend merge triggers still need separate review.

`configure-existing-worker.yml` targets the two existing hosts only. It requires
a validated engine, a stopped service and protected original service backup.
It installs a removable service override and current bucket setting, without
starting services. The GPU runtime disk has a persistent mount and service mount
dependency. Review host-specific paths, UID and disk UUID before reuse elsewhere.

`dev/switch-worker-engine.sh activate|rollback cpu|gpu` preserves the old engine.
`dev/rollback-existing-worker.sh cpu|gpu` restores the old service/engine and,
when backed up, the separate CPU client filter repair. It leaves Celery stopped.
Install both scripts under `/usr/local/libexec` before cutover and create the
protected original service/environment backups required by the scripts first.
These helpers do not create snapshots or replace a backup plan.

The later rehearsal-only sections describe isolated preparation, not an
instruction to redeploy production or recreate its existing runtime disk.

`stage-worker-runtime.yml` is a separate rehearsal entry point for a fresh,
dedicated disk mounted at `/mnt/shapeworks-rehearsal`. It invokes
`dev/install-staged-worker-runtime.sh` with a 25-minute limit, then prepares the
service using the variables below. It is not wired to production deployment.
The installer runs as the disk owner (not root), refuses existing installations,
checks the engine archive, uses an isolated HOME/Conda/cache, applies the narrowly
guarded ITK wheel metadata correction and the tested Cloud dependency constraints,
and requires CUDA to be available. An interrupted installation is retained for
inspection; do not delete/retry it blindly. This entry point is GPU-specific.

Do not copy engine libraries into `/usr/local/lib`: the existing GPU machine has
a legacy ShapeWorks libdbus there which shadows Ubuntu's library and prevents
D-Bus startup. The rehearsal uses no global library copies. Any repair of the
existing host libraries requires a separate backed-up, reviewed change.

`stage-worker-service.yml` prepares a separate service definition under
`/opt/shapeworks-rehearsal`. It does **not** provision the engine/Python environment,
register a systemd service, start a worker, enable boot startup, or replace the
existing `celery.service`. It is not called by the production deployment workflow.

Required variables:

- `runtime_prefix`: already installed candidate Python 3.12 environment containing
  compatible Cloud dependencies, Django 5.2, ShapeWorks and DeepSSM.
- `engine_root`: separate, verified ShapeWorks 6.7.0 installation.
- `project_root`: staged Cloud source checkout, not a modified live checkout.
- `stage_environment`: disposable development configuration and local test
  database, queue, API and MinIO endpoints. Production endpoints are rejected.

Optional `stage_pool` is `prefork` or `threads`; `stage_queue` must start with
`validation-`. Supply the actual non-root test identity via `stage_user` and
`stage_group` when `nobody`/`nogroup` are unsuitable.

Run only against an explicitly selected rehearsal host, with sufficient permissions
to create the staging directory. Keep environment-variable files out of Git.
The playbook validates imports and dependencies before writing service files.

After staging, review the generated unit and validate it with the host's
`systemd-analyze verify`. Starting it is a separate controlled test: first ensure
network isolation, local test endpoints, no production worker consumption, and a
bounded shutdown/cleanup plan. Generated unit has a ten-minute runtime limit,
no automatic restart and no boot-enable section. Stop both AWS instances after
the rehearsal and verify their stopped states.

Passing local file-generation tests is not proof of systemd startup, GPU execution,
complete installation, or production deployment compatibility.

## Prepare a reversible production-service override (no activation)

`prepare-worker-switch.yml` reads the existing `/etc/systemd/system/celery.service`,
requires its inspected command to match `worker_arguments`, checks the candidate
engine/dependencies, and saves a content-addressed copy of the original unit under
the protected `/opt/shapeworks-rehearsal/switch` directory. It renders an override
and validates a combined candidate unit with `systemd-analyze verify`. It never
writes under `/etc/systemd`, reloads systemd, starts a worker, or changes its queue.
Existing environment-file references, identity and service options are retained.

This is preparation, not a deployment or complete rollback procedure. Before
activation, verify persistent storage/mounts, candidate permissions for the actual
service user, configuration/queue compatibility and the live test/rollback plan.
In particular the rehearsal disk is manually mounted: do not enable a production
service that relies on it at boot without an explicitly validated mount plan.
The original service backup can contain sensitive settings and must remain root-only.

Queue routing is a separate activation gate: Cloud sends DeepSSM jobs explicitly
to `gpu`, but the inspected GPU systemd command has no `--queues` option. The
preparation playbook deliberately preserves that command rather than guessing.
Check the effective worker queue configuration and any other worker supervisors
before activation; the separately tested `validation-*` queue is not evidence
that the production `gpu` queue is consumed.
