# NSP image

This folder builds the NSP container image, `karolchlasta/genesis-sim`. The image holds the
simulators, the NSP scripts that run inside the container, and the AWS CLI used in S3 mode.

## Contents

| Path | What it is |
| --- | --- |
| `/opt/genesis/genesis` | GENESIS 2.6.2 without X (`nxgenesis`), its startup files and the scripts on its `SIMPATH` |
| `/opt/genesis/pgenesis` | PGENESIS (`pgenesis`, `nxpgenesis`), built with Open MPI |
| `/opt/aws-cli` | AWS CLI version 2 |
| `/usr/local/nsp-server/src/sh` | the NSP scripts, `runSim.sh` among them |
| `/nsp/models` | volume: the models, one folder per model, for example a clone of [nsp-model](https://github.com/KarolChlasta/nsp-model) |
| `/nsp/data` | volume: experiments, statistics and queues |
| `/nsp/work` | the folder the simulations run in |

The base image is Ubuntu 24.04, pinned by digest. GENESIS comes from the
[v2.6.2 release](https://github.com/WarsawIQ/genesis-2.5/releases/tag/v2.6.2) of
WarsawIQ/genesis-2.5 ([doi:10.5281/zenodo.23451767](https://doi.org/10.5281/zenodo.23451767)).
The build checks the SHA-256 of its source archive and applies the patches in [patches/](patches/),
each of which describes its change. The AWS CLI is installed after its signature is checked
against the AWS CLI key in [aws-cli-public-key.asc](aws-cli-public-key.asc), as described in the
[AWS CLI installation guide](https://docs.aws.amazon.com/cli/latest/userguide/getting-started-install.html).
The image keeps no compiler.

The container runs as the user `nsp` (uid 1000), so the folder mounted at `/nsp/data` must be
writable by uid 1000. As a non-root user, `lshw` reports less hardware detail in the system
statistics of an experiment.

## Building

From the root of the repository:

```sh
docker build -t karolchlasta/genesis-sim:2-dev nsp-server
```

## Running

With no command, the container starts in the storage mode set by `nsp_storage`:

- `local` (the default): the container waits for simulations started in it by `runSimLocally`;
- `s3`: the container takes simulations from the queue in the bucket, one at a time, and checks the
  queue every `NSP_QUEUE_INTERVAL` seconds (default 180).

A single simulation can also be run directly. With nsp-model cloned to `models` and an empty
`data` folder:

```sh
docker run --rm \
  -v "$PWD/models:/nsp/models:ro" -v "$PWD/data:/nsp/data" \
  --entrypoint runSim.sh karolchlasta/genesis-sim:2-dev \
  --simulator genesis --modelName RetNet40 --simSuffix test-01 --simDesc RetNet40 \
  --simTime 0.05 --columnDepth 3 --parallelMode 0 --modelInput A
```

The last line of the output names the experiment folder under `data`. `runSim.sh --help` lists
every option.

## Settings

| Variable | Meaning | Default |
| --- | --- | --- |
| `nsp_storage` | `local` or `s3` | `local` |
| `nsp_s3_bucket` | the bucket, in `s3` mode | none |
| `nsp_s3_prefix` | a key prefix inside the bucket | none |
| `nsp_region` | the AWS region, unless `AWS_REGION` or `AWS_DEFAULT_REGION` is set | none |
| `nsp_aws_profile` | the AWS profile, unless `AWS_PROFILE` is set | none |
| `NSP_RESULTS_WAIT` | seconds to wait after the simulator ends before the results are collected | `120` |
| `NSP_QUEUE_INTERVAL` | seconds between checks of the queue, in `s3` mode | `180` |

In `s3` mode the credentials come from the standard AWS credential chain. The image holds none.

## Testing

`tests/smoke/run.sh [IMAGE]` runs two short simulations in the image, with the models of nsp-model
at a pinned commit: RetNet40 on GENESIS, and 2neurons on PGENESIS on three processes. It checks
the results, the exit status of the simulators and the global statistics. CI
(`.github/workflows/ci.yml`) builds the image and runs this test on every push and pull request.
