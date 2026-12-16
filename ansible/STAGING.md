# ShapeWorks 6.7.0 worker deployment

Existing CPU/GPU workers were switched to 6.7.0, preserving their old engines.
A live browser test passed Groom, Optimize and Analyze and reopened saved results.
Full live DeepSSM and clean-machine deployment are not certified.

`configure-existing-worker.yml` requires the engine already installed/selected,
Celery stopped, and the original service backed up under
`/var/lib/shapeworks-rollback/deploy-20261216`. It installs a removable override,
current bucket setting and persistent GPU runtime disk mount, without starting
services. Paths, GPU UID996 and disk UUID are specific to these two hosts.

Install `dev/switch-worker-engine.sh` and `dev/rollback-existing-worker.sh` into
`/usr/local/libexec` before cutover. The first accepts `activate|rollback cpu|gpu`;
the second accepts `cpu|gpu` and restores original service/engine settings,
including the separately backed-up CPU client repair, leaving Celery stopped.
Keep disk snapshots and original configurations; these scripts do not create them.

`dev/install-staged-worker-runtime.sh` installs onto an empty dedicated mounted
GPU disk, checks the 6.7.0 archive/dependencies and requires CUDA. It refuses to
overwrite an existing environment. It is not a general automated deployer.
Do not copy engine libraries globally into `/usr/local/lib`.

The old automatic worker workflow is temporarily suspended with Luke's approval;
the destructive legacy playbook refuses to run. Re-enable only after validating
its replacement. Heroku/frontend merge triggers need separate review.

Rehearsal-only service generators are preserved on the fork branch
`deployment-rehearsal-tools-6.7.0`, outside this PR. Workers are stopped after tests
to control cost; saved results remain available, but new jobs need running workers.
Never run the destructive client test suite against production.
