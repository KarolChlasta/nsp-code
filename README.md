# NSP: Neural Simulation Pipeline

[![Paper](https://img.shields.io/badge/DOI-10.3389%2Ffninf.2023.1122470-blue)](https://doi.org/10.3389/fninf.2023.1122470)
[![Software DOI](https://zenodo.org/badge/DOI/10.5281/zenodo.25362998.svg)](https://doi.org/10.5281/zenodo.25362998)
[![Licence](https://img.shields.io/badge/licence-GPL--2.0-blue)](LICENSE.md)

NSP runs simulations of biologically realistic neural networks in
[GENESIS](https://genesis-sim.org/) and PGENESIS (Parallel GENESIS), packaged in a Docker
container, on a workstation or in the AWS cloud. A simulation is described by one line of a
plain-text queue; NSP takes the model, sets its parameters, runs the simulator, and stores the
model, the results and a line of global statistics together in Amazon S3, so that every
experiment can be traced and repeated.

The user scripts are written in Bash (Linux and macOS) and PowerShell (Windows).

![Overview of NSP](img/NSP_Simple.png)

## Citation

If you use NSP in your work, please cite the paper:

> Chlasta, K., Sochaczewski, P., Wójcik, G. M., & Krejtz, I. (2023). Neural Simulation Pipeline:
> Enabling container-based simulations on-premise and in public clouds. *Frontiers in
> Neuroinformatics*, 17, 1122470. https://doi.org/10.3389/fninf.2023.1122470

The software is archived on Zenodo:
[doi:10.5281/zenodo.25362998](https://doi.org/10.5281/zenodo.25362998) (all versions). NSP is
also the subject of the doctoral thesis *Neural Simulation Pipeline for Liquid State Machines*
(Polish-Japanese Academy of Information Technology), defended on 24 July 2023.

## Versions

| Version | Code | Docker image | Archive |
|---|---|---|---|
| [v1.0](https://github.com/KarolChlasta/nsp-code/releases/tag/v1.0) | as published in the paper | `karolchlasta/genesis-sim:prod` | [10.5281/zenodo.25362999](https://doi.org/10.5281/zenodo.25362999) |
| [v1.0.1](https://github.com/KarolChlasta/nsp-code/releases/tag/v1.0.1) | this branch: v1.0 set up to run on current systems with an S3 bucket of your own | `karolchlasta/genesis-sim:1.0.1` | [10.5281/zenodo.25364419](https://doi.org/10.5281/zenodo.25364419) |
| 2.0 | in development on the branch [`v2`](https://github.com/KarolChlasta/nsp-code/tree/v2) | | |

v1.0.1 runs the same simulation code and the same GENESIS 2.4 build as v1.0, so it gives the same
results; the changes are listed in [its release notes](docs/releases/v1.0.1.md). Version 2.0 runs
without an AWS account by default, keeps Amazon S3 as an option, takes AWS credentials from the
standard AWS credential chain and moves to GENESIS 2.5.3.

## How NSP works

- **User scripts** (`scripts/sh`, `scripts/ps1`) run on your computer. They start and stop the
  NSP container, hand it simulation queues and fetch the results.
- **The container** (`karolchlasta/genesis-sim`, built from `nsp-server`) holds GENESIS 2.4 and
  PGENESIS on Ubuntu 18.04 and the scripts that run a simulation (`nsp-server/src/sh`).
- **Models** come from the [nsp-model](https://github.com/KarolChlasta/nsp-model) repository,
  for example RetNet40, a retina connected to a column of neurons, and 2neurons for PGENESIS.
  They are kept in your S3 bucket under `models/genesis/`.
- **Queues** are text files of simulation lines. The *local queue* is run by a container on your
  computer; the *remote queue* is kept in S3 and taken one simulation at a time by every running
  NSP container, on your computer or in the cloud.
- **Results** go to `experiments/<id>/` in the bucket, with the model as run in `model/` and the
  simulator output in `results/`. Each experiment also adds a line to
  `experiments/globalStatistics.nsp`.
- **Cloud deployment**: `infra/` and `modules/` hold the Terraform code for running NSP
  containers on Amazon ECS with AWS Fargate, as shown in Figure 4 of the paper.

## Requirements

- [Docker](https://docs.docker.com/get-docker/) (Docker Engine or Docker Desktop). The image is
  built for `linux/amd64`.
- An AWS account with an S3 bucket for NSP, and
  [AWS CLI version 2](https://docs.aws.amazon.com/cli/latest/userguide/getting-started-install.html)
  on your computer.
- Git, and Bash on Linux and macOS or PowerShell on Windows.

## Getting started

The commands below are for Linux and macOS. On Windows, run the PowerShell scripts of the same
names from `scripts\ps1`, for example `.\startNspContainer.ps1`. If PowerShell does not run them,
allow local scripts for your user with
`Set-ExecutionPolicy -Scope CurrentUser -ExecutionPolicy RemoteSigned`.

1. **Get the code.**

   ```bash
   git clone https://github.com/KarolChlasta/nsp-code.git
   cd nsp-code
   ```

2. **Configure NSP.** Copy the template and fill in the copy:

   ```bash
   cp config.nsp.example config.nsp
   ```

   | Setting | Value |
   |---|---|
   | `nsp_s3_bucket` | the name of your S3 bucket, for example `my-lab-nsp` |
   | `nsp_region` | the AWS Region of the bucket, for example `eu-west-1` |
   | `nsp_aws_access_key_id`, `nsp_aws_secret_access_key` | the access key the container uses for the bucket |
   | `nsp_scientist_name`, `nsp_scientist_surname`, `nsp_scientist_email`, `nsp_project_info` | recorded with every experiment |

   `config.nsp` is listed in `.gitignore`, so it stays on your computer. Give the container a key
   whose permissions are limited to the NSP bucket. The scripts on your computer use the AWS CLI
   with your own credentials, for example from `aws configure`.

3. **Load the models into your bucket.** This clones nsp-model and copies the models to
   `models/genesis/` in the bucket:

   ```bash
   cd scripts/sh
   ./loadModels.sh
   ```

   On Windows, which has no `loadModels.ps1`, run the same two steps in PowerShell:

   ```powershell
   git clone https://github.com/KarolChlasta/nsp-model.git
   aws s3 cp nsp-model s3://my-lab-nsp/models/genesis --recursive --exclude "*.md" --exclude ".*"
   ```

4. **Start an NSP container.**

   ```bash
   ./pullNspImage.sh
   ./startNspContainer.sh &
   ```

5. **Run the sample simulations.** Three runs of RetNet40 with the input patterns `0`, `A` and
   `1` check the whole pipeline; their results are copied into the current folder:

   ```bash
   ./runSampleSim.sh
   ```

Every script shows its options with `-h`.

## Running simulations

### The queue format

A queue file has one simulation per line, ending with a semicolon:

```text
runSim.sh --simulator genesis --modelName RetNet40 --simSuffix First-Local-e1 --simDesc RetNet40 --simTimeStepInSec 0.00005 --simTime 1 --columnDepth 25 --synapticProbability 0.1 --retX 5 --retY 8 --parallelMode 0 --numNodes 1 --modelInput A;
runSim.sh --simulator pgenesis --modelName 2neurons --simSuffix First-Local-e4 --simDesc 2neurons --simTimeStepInSec 0.00005 --simTime 1 --parallelMode 1 --numNodes 3;
```

| Option | Meaning |
|---|---|
| `--simulator` | `genesis`, or `pgenesis` for parallel models |
| `--modelName` | a model in the bucket, such as `RetNet40` |
| `--simSuffix`, `--simDesc` | a suffix of the experiment's name and a short description |
| `--simTimeStepInSec`, `--simTime` | the time step and the simulated time, in seconds |
| `--columnDepth` | the depth of the column of neurons |
| `--synapticProbability` | the probability of a synapse between two neurons |
| `--retX`, `--retY` | the size of the retina |
| `--parallelMode`, `--numNodes` | `0` runs GENESIS; `1` runs PGENESIS on the given number of nodes |
| `--modelInput` | the input pattern, such as `0`, `1` or `A` |

NSP puts these values into the model wherever it refers to them as `$simTime$`, `$retX$` and so
on. The folder `nsp-queues` holds sample queues.

### On your computer

Put your simulations in a queue file and give it to the running container:

```bash
./runSimLocally.sh -f ../../nsp-queues/localNspQueue.nsp
```

### In the cloud

Upload a queue to the remote queue in S3. Every running NSP container, local or in Amazon ECS,
takes the next simulation from it:

```bash
./runSimRemotely.sh -f ../../nsp-queues/remoteNspQueue.nsp
./showNspQueue.sh --remote
```

### Results

```bash
./listSim.sh -n 10
./downloadSim.sh --uri s3://my-lab-nsp/experiments/2022-11-29-111703_RetNet40_5x8_50_0_1_AWS-Docker
```

An experiment's name gives the date and time it started, the model and its main parameters, and
the suffix. When all simulations have finished, stop the container with `./stopNspContainer.sh`.

## Scripts

| Script | Purpose |
|---|---|
| `pullNspImage` | download the NSP image (`1.0.1` by default) |
| `startNspContainer`, `stopNspContainer` | start an NSP container, or stop and remove it |
| `loadModels` | copy the models of nsp-model into the bucket |
| `listModels` | list the models in the bucket |
| `runSampleSim` | run the three sample simulations and download their results |
| `runSimLocally` | run a queue file in the latest NSP container |
| `runSimRemotely` | upload a queue file as the remote queue |
| `showNspQueue` | show the local queue of a container, or the remote queue with `--remote` |
| `showSimStatus` | show the progress of the current simulation |
| `listSim`, `downloadSim` | list the latest experiments, and download one |
| `showNspContainers`, `showNspContainerLogs`, `loginNspContainer` | list NSP containers, show a container's output, open a shell in it |
| `buildNspImage`, `pushNspImage` | build and publish NSP images (Bash only) |
| `deleteNSPImages` | remove the NSP images from your computer (`deleteNspImages.ps1` on Windows) |

## Building the image

The image of v1.0.1 is the image cited in the paper with the scripts of this release. To build it
yourself, from the root of the repository:

```bash
docker build -f nsp-server/Dockerfile.1.0.1 -t karolchlasta/genesis-sim:local nsp-server
cd scripts/sh
./startNspContainer.sh --tag local &
```

`pushNspImage.sh` publishes images under any tag except `prod`, which stays as cited in the paper.

## Authors

- Karol Chlasta (karol at chlasta.pl)
- Paweł Sochaczewski (psochaczewski at wp.pl)

## Licence

GNU General Public License, version 2. See [LICENSE.md](LICENSE.md).
