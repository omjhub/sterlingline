# SterlingLine build agent: one pipeline job per pod, then the pod is deleted (ADR-0005).
#
# Build from the repository root (the pinned tool installer is copied in), then load it
# into the kind node. It is never pushed to a public registry:
#   docker build -f lab/agent/Dockerfile -t sterlingline/azp-agent:5.282.0-1 .
#   scripts/lab-cluster.sh image   (builds it and streams it into the node)
#
# Base images are pinned by digest with scripts/pin-images.sh. Change the tag above, in
# lab/agent/k8s/kustomization.yaml and in lab/agent/k8s/template-job.yaml together.

# buildctl, the BuildKit client, comes from the same BuildKit release as the daemon.
FROM moby/buildkit:v0.35.2-rootless@sha256:0d706fe3ed5604c894881c3c2b15a15f786f90520c3e40d3954b93c03db52585 AS buildkit

FROM ubuntu:24.04@sha256:541f4bc68ba6724c7bbf055e3f8e9fd1be134f690a5521a22e7904249ed82f09

# The agent release that Azure DevOps Services runs (the one marked Latest, not a
# pre-release). SHA-256 values are copied from that release's notes on GitHub: reviewed
# code, never a checksum downloaded next to the file.
ARG AGENT_VERSION=5.282.0
ARG AGENT_SHA256_ARM64=aafb00197384cfb9923e8c969205991d3a5b88d84b3be39257ebe8e5e89b47a8
ARG AGENT_SHA256_X64=d7a8f9cc0241dbd2d1b26b7ee225ca518fd07e62176aa04668ef1a90a9e41188
ARG TARGETARCH

ENV DEBIAN_FRONTEND=noninteractive
SHELL ["/bin/bash", "-o", "pipefail", "-c"]

# What the pipelines use (the same as the Phase 1 VM agent had): git, curl, jq,
# Python with venv, zip tools; ssh-keygen (openssh-client) for the signed-commit check.
# The rest is what the .NET 10 agent needs on Ubuntu 24.04.
# Ubuntu packages are not pinned to versions (DL3008): the base image is pinned by digest,
# and each rebuild takes the current security updates, which is what we want for a build
# machine. The image's SBOM (Step 4) records exactly what went in.
# hadolint ignore=DL3008
RUN apt-get update -q \
 && apt-get upgrade -y -q \
 && apt-get install -y -q --no-install-recommends \
      ca-certificates curl git jq openssh-client python3 python3-pip python3-venv \
      unzip zip tzdata \
      libicu74 libkrb5-3 liblttng-ust1t64 libssl3t64 libstdc++6 zlib1g \
 && rm -rf /var/lib/apt/lists/*

# Azure CLI from Microsoft's signed repository, with the key fingerprint checked: the
# AzureCLI@2 task needs it for workload identity service connections.
COPY lab/agent/install-azure-cli.sh /tmp/install-azure-cli.sh
RUN bash /tmp/install-azure-cli.sh \
 && rm -f /tmp/install-azure-cli.sh \
 && rm -rf /var/lib/apt/lists/*

# The agent itself, verified against the pinned SHA-256 before it is unpacked.
RUN set -eu; \
    case "$TARGETARCH" in \
      arm64) pkg=linux-arm64; sha="$AGENT_SHA256_ARM64" ;; \
      amd64) pkg=linux-x64;   sha="$AGENT_SHA256_X64" ;; \
      *) echo "Unsupported architecture: $TARGETARCH" >&2; exit 1 ;; \
    esac; \
    curl -fsSL --retry 3 --proto '=https' --tlsv1.2 -o /tmp/agent.tar.gz \
      "https://download.agent.dev.azure.com/agent/${AGENT_VERSION}/vsts-agent-${pkg}-${AGENT_VERSION}.tar.gz"; \
    echo "${sha}  /tmp/agent.tar.gz" | sha256sum -c -; \
    mkdir -p /opt/azp-agent; \
    tar -xzf /tmp/agent.tar.gz -C /opt/azp-agent; \
    rm -f /tmp/agent.tar.gz

COPY --from=buildkit /usr/bin/buildctl /usr/local/bin/buildctl

# A fixed, non-root user (uid 10001), so Kubernetes can prove the pod is not root.
RUN groupadd --gid 10001 agent \
 && useradd --uid 10001 --gid 10001 --create-home --home-dir /home/agent --shell /bin/bash agent \
 && install -d -o 10001 -g 10001 /azp /azp/agent /opt/sterlingline-tools

# The pipeline's pinned tools, installed now with the same script and hashes the pipelines
# use. Every job starts with them in place instead of downloading them again; a version
# not baked in (after tools/ci changes) is still downloaded and checked at run time.
ENV AGENT_TOOLSDIRECTORY=/opt/sterlingline-tools
COPY --chown=10001:10001 tools/ci/ /tmp/ci/
USER 10001:10001
RUN /tmp/ci/install-tools.sh terraform tflint conftest opa gitleaks checkov semgrep \
 && rm -rf /tmp/ci

USER root
# The folder is created first: COPY --chmod would give a folder it creates the file's mode
# (0644, not searchable), and the non-root reaper could not open the filter.
RUN install -d -m 0755 /usr/local/share/azp
COPY --chmod=0755 lab/agent/azp-register.sh lab/agent/azp-run.sh lab/agent/azp-reap.sh /usr/local/bin/
COPY --chmod=0644 lab/agent/stale-agents.jq /usr/local/share/azp/stale-agents.jq

LABEL org.opencontainers.image.title="sterlingline-azp-agent" \
      org.opencontainers.image.source="https://github.com/omjhub/sterlingline" \
      org.opencontainers.image.description="Ephemeral Azure Pipelines agent for the SterlingLine lab"

USER 10001:10001
# Build-time check: the agent user can run every script and read the reaper's filter.
RUN test -x /usr/local/bin/azp-register.sh && test -x /usr/local/bin/azp-run.sh \
 && test -x /usr/local/bin/azp-reap.sh && test -r /usr/local/share/azp/stale-agents.jq
WORKDIR /azp
ENTRYPOINT ["/usr/local/bin/azp-run.sh"]
