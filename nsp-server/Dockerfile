# NSP 2.0: GENESIS 2.6.2 and PGENESIS on Ubuntu 24.04, with the NSP scripts.
#
# Build from the root of nsp-code:
#   docker build -t karolchlasta/genesis-sim:2-dev nsp-server
#
# GENESIS comes from the v2.6.2 release of WarsawIQ/genesis-2.5
# (doi:10.5281/zenodo.23451767). Its source archive is checked against the
# SHA-256 below before anything is built from it, and the patches in patches/
# are applied to it (each one describes its change).

# Ubuntu 24.04, pinned by digest; Dependabot proposes updates of this line.
FROM ubuntu:24.04@sha256:b70dd3c4c01054b2d52f59986b17a9b070612a0a8eee1bc8a8dde885bd120e18 AS base

# ---------------------------------------------------------------------------
# GENESIS and PGENESIS, built for the CPU with Open MPI
# ---------------------------------------------------------------------------
FROM base AS genesis

SHELL ["/bin/bash", "-o", "pipefail", "-c"]

ARG GENESIS_VERSION=2.6.2
ARG GENESIS_SHA256=217240c07b9d30f5fdef1ab89c362fc78dd0f68b0d575f26ed7d9ceb379e17a5

RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        bison build-essential ca-certificates curl flex libfl-dev libncurses-dev libopenmpi-dev openmpi-bin patch tcsh \
    && rm -rf /var/lib/apt/lists/*

RUN curl -fsSL -o /tmp/genesis.tar.gz \
        "https://github.com/WarsawIQ/genesis-2.5/archive/refs/tags/v${GENESIS_VERSION}.tar.gz" \
    && echo "${GENESIS_SHA256}  /tmp/genesis.tar.gz" | sha256sum -c - \
    && mkdir -p /opt/genesis \
    && tar -xzf /tmp/genesis.tar.gz -C /opt/genesis --strip-components=1 \
        "genesis-2.5-${GENESIS_VERSION}/genesis" "genesis-2.5-${GENESIS_VERSION}/pgenesis" \
    && rm /tmp/genesis.tar.gz

COPY patches/ /tmp/patches/
WORKDIR /opt/genesis
RUN for p in /tmp/patches/*.patch; do patch -p1 --forward --no-backup-if-mismatch < "$p" || exit 1; done

# GENESIS without X (nxgenesis), installed in its own tree. PGENESIS links the
# CPU hines library under the name hineslib_cpu.o, as in
# cluster_bringup/13_build_pgenesis.sh of GENESIS 2.6.2.
WORKDIR /opt/genesis/genesis/src
RUN make nxall > /tmp/genesis-build.log 2>&1 || { tail -n 60 /tmp/genesis-build.log; exit 1; }
RUN make nxinstall > /tmp/genesis-install.log 2>&1 || { tail -n 60 /tmp/genesis-install.log; exit 1; } \
    && cp ../lib/hineslib.o ../lib/hineslib_cpu.o

# The PGENESIS install reports errors from some helpers and still builds the
# binary, so the binary is what is checked. The install writes its startup files
# with csh scripts, hence tcsh above. The launch wrapper is regenerated so that
# it finds its own location (docs/BUILDING.md of GENESIS 2.6.2).
WORKDIR /opt/genesis/pgenesis
RUN make nxinstall > /tmp/pgenesis-build.log 2>&1; \
    test -x bin/Linux/nxpgenesis || { tail -n 60 /tmp/pgenesis-build.log; exit 1; }
RUN sh regen_pgenesis_wrapper.sh && test -s bin/pgenesis && test -s startup/.nxpsimrc

# Keep what runs: the binaries, the startup files, the scripts on SIMPATH and
# the licences.
RUN mkdir -p /out/genesis /out/pgenesis \
    && cp -a bin startup /out/pgenesis/
WORKDIR /opt/genesis/genesis
RUN cp -a nxgenesis .simrc .nxsimrc startup Scripts AUTHORS COPYRIGHT GPLicense LGPLicense /out/genesis/

# ---------------------------------------------------------------------------
# AWS CLI version 2, installed after its signature is verified as AWS documents
# (https://docs.aws.amazon.com/cli/latest/userguide/getting-started-install.html)
# ---------------------------------------------------------------------------
FROM base AS awscli

SHELL ["/bin/bash", "-o", "pipefail", "-c"]

# The fingerprint of the AWS CLI Team key, as published by AWS. The key expires
# on 2027-07-01; replace aws-cli-public-key.asc with the new key from the page
# above before then.
ARG AWS_CLI_KEY_FINGERPRINT=FB5DB77FD5C118B80511ADA8A6310ACC4672475C

RUN apt-get update \
    && apt-get install -y --no-install-recommends ca-certificates curl gnupg unzip \
    && rm -rf /var/lib/apt/lists/*

COPY aws-cli-public-key.asc /tmp/aws-cli-public-key.asc
WORKDIR /tmp
RUN set -e; \
    case "$(uname -m)" in \
        x86_64) arch=x86_64 ;; \
        aarch64) arch=aarch64 ;; \
        *) echo "no AWS CLI build for $(uname -m)" >&2; exit 1 ;; \
    esac; \
    curl -fsSL -o awscliv2.zip "https://awscli.amazonaws.com/awscli-exe-linux-${arch}.zip"; \
    curl -fsSL -o awscliv2.sig "https://awscli.amazonaws.com/awscli-exe-linux-${arch}.zip.sig"; \
    export GNUPGHOME=/tmp/gnupg; mkdir -m 700 "$GNUPGHOME"; \
    gpg --batch --import aws-cli-public-key.asc; \
    gpg --batch --with-colons --fingerprint > fingerprints.txt; \
    grep -q "^fpr:::::::::${AWS_CLI_KEY_FINGERPRINT}:" fingerprints.txt; \
    gpg --batch --verify awscliv2.sig awscliv2.zip; \
    unzip -q awscliv2.zip; \
    ./aws/install --install-dir /opt/aws-cli --bin-dir /opt/aws-cli/bin; \
    rm -rf /tmp/aws /tmp/awscliv2.zip /tmp/awscliv2.sig /tmp/fingerprints.txt "$GNUPGHOME"

# ---------------------------------------------------------------------------
# The NSP image
# ---------------------------------------------------------------------------
FROM base

ARG NSP_VERSION=2.0.0-dev
ARG GENESIS_VERSION=2.6.2

LABEL org.opencontainers.image.title="NSP: Neural Simulation Pipeline" \
      org.opencontainers.image.description="GENESIS ${GENESIS_VERSION} and PGENESIS with the NSP scripts" \
      org.opencontainers.image.source="https://github.com/KarolChlasta/nsp-code" \
      org.opencontainers.image.version="${NSP_VERSION}" \
      org.opencontainers.image.licenses="GPL-2.0-only"

# Runtime libraries only. lshw, lscpu, lsblk, lspci and smem give the system
# statistics recorded with every experiment; tcsh runs the PGENESIS wrapper;
# GENESIS looks up symbols of its own binary with nm (binutils).
# PGENESIS uses Open MPI: under the mpirun of the MPICH 4.2 packages of Ubuntu
# 24.04, the processes of a job do not find each other.
RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        binutils ca-certificates libncurses6 lshw openmpi-bin pciutils smem tcsh \
    && rm -rf /var/lib/apt/lists/*

COPY --from=genesis /out/ /opt/genesis/
COPY --from=awscli /opt/aws-cli/ /opt/aws-cli/
COPY start.sh /usr/local/nsp-server/start.sh
COPY src/sh/ /usr/local/nsp-server/src/sh/

# The user nsp (uid 1000, the uid of the first user on most Linux systems, so
# that files in mounted host folders stay theirs) owns /nsp: the models, the
# data and the work folder. Its .simrc and .psimrc are those of GENESIS and
# PGENESIS; .psimrc also puts the neurokit prototypes on SIMPATH, as .simrc
# does, since models such as 2neurons include them.
RUN userdel --remove ubuntu \
    && useradd --uid 1000 --create-home --shell /bin/bash nsp \
    && cp /opt/genesis/genesis/.simrc /home/nsp/.simrc \
    && { cat /opt/genesis/pgenesis/startup/.nxpsimrc; \
         echo 'setenv SIMPATH {getenv SIMPATH} /opt/genesis/genesis/Scripts/neurokit /opt/genesis/genesis/Scripts/neurokit/prototypes'; \
       } > /home/nsp/.psimrc \
    && chown nsp:nsp /home/nsp/.simrc /home/nsp/.psimrc \
    && mkdir -p /nsp/data /nsp/models /nsp/work \
    && chown -R nsp:nsp /nsp

ENV NSP_GENESIS_DIR=/opt/genesis \
    NSP_DATA_DIR=/nsp/data \
    NSP_MODELS_DIR=/nsp/models \
    NSP_WORK_DIR=/nsp/work/simulation \
    OMPI_MCA_rmaps_base_oversubscribe=1 \
    OMPI_MCA_btl_vader_single_copy_mechanism=none \
    PATH=/usr/local/nsp-server/src/sh:/opt/genesis/genesis:/opt/genesis/pgenesis/bin:/opt/aws-cli/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin

# The user nsp, given by number so that a container runtime can check that it
# is not root.
USER 1000:1000
WORKDIR /nsp/work
VOLUME ["/nsp/data", "/nsp/models"]
ENTRYPOINT ["bash", "/usr/local/nsp-server/start.sh"]
