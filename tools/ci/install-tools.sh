#!/usr/bin/env bash
# Installs the pipeline's tools at pinned versions, checking every download against a
# SHA-256 written in this file (reviewed code), never against a checksum fetched at the
# same time as the file. A tampered or swapped download fails the job.
#
# Usage: tools/ci/install-tools.sh terraform tflint conftest opa gitleaks checkov semgrep slsec
#
# Tools are cached per version in the agent's tool directory, so later runs skip the
# download. In Azure Pipelines each tool's folder is added to PATH for the next steps.
# Upgrade a tool: change its version and both hashes below, in a reviewed pull request.
set -euo pipefail

TERRAFORM_VERSION=1.17.3
TFLINT_VERSION=0.66.0
TFLINT_AZURERM_VERSION=0.33.0
CONFTEST_VERSION=0.71.1
OPA_VERSION=1.23.3
GITLEAKS_VERSION=8.30.1

case "$(uname -m)" in
  x86_64)        arch=amd64 ;;
  aarch64|arm64) arch=arm64 ;;
  *) echo "Unsupported CPU: $(uname -m)" >&2; exit 1 ;;
esac

# SHA-256 of each release file, copied from the project's published checksums.
declare -A SHA=(
  [terraform-amd64]=c020da3e2b9e6ab1484119034bfe4233aa2b1669fc10e2455edded020ccd0510
  [terraform-arm64]=f776c79bfd8ab9c2ddef36a2a2c27b8b44f9cd0ab56f7e6ce1e39e5884a985db
  [tflint-amd64]=22be11cadc25cd02401e94c0ccc91aa63467debb8485c2a755d98f4c0a9d1e2e
  [tflint-arm64]=1105a0a5ddee7cdac7957a3475571a946b839192ea1bc0c722c6c4686001067e
  [tflint-azurerm-amd64]=cd372389bd9ef17096ed7a9fbd856c0122521df141301685e974b269322819a8
  [tflint-azurerm-arm64]=defe24ecc0b7d86629e1e9cb949e95b8cafc775bacd8d916f6d67a1b8c5b0928
  [conftest-amd64]=c3f6b2a753bd56e377a1e51a95ae3e057f926f2e9139f7d5b5dfbbaf810f7985
  [conftest-arm64]=218c682e110ae7e826dc14a746a6f9b43eb782643dbe730b771fd305634e3f47
  [opa-amd64]=eb9f15fa31dcef64b0becae753dbd3e27ec6fe7641748614d4ea7903af50bd1c
  [opa-arm64]=74ebcc877967025eefbf609436ae620470ddb6a504547d577b717c5610fc85c5
  [gitleaks-amd64]=551f6fc83ea457d62a0d98237cbad105af8d557003051f41f3e7ca7b3f2470eb
  [gitleaks-arm64]=e4a487ee7ccd7d3a7f7ec08657610aa3606637dab924210b3aee62570fb4b080
)

here="$(cd "$(dirname "$0")" && pwd)"
root="${AGENT_TOOLSDIRECTORY:-$HOME/.cache}/sterlingline"
mkdir -p "$root"

in_pipeline() { [[ -n "${TF_BUILD:-}" ]]; }

add_to_path() {
  export PATH="$1:$PATH"
  if in_pipeline; then echo "##vso[task.prependpath]$1"; fi
}

# fetch URL SHA256 OUTFILE: download, then refuse the file unless its hash matches.
fetch() {
  local url="$1" want="$2" out="$3"
  curl -fsSL --retry 3 --proto '=https' --tlsv1.2 -o "$out" "$url"
  local got
  got="$(sha256sum "$out" | cut -d' ' -f1)"
  if [[ "$got" != "$want" ]]; then
    echo "##vso[task.logissue type=error]Checksum mismatch for $url (expected $want, got $got)" >&2
    rm -f "$out"
    exit 1
  fi
}

unzip_to() { python3 -c 'import sys, zipfile; zipfile.ZipFile(sys.argv[1]).extractall(sys.argv[2])' "$1" "$2"; }

# install NAME VERSION URL ARCHIVE_TYPE BINARY_NAME
install_binary() {
  local name="$1" version="$2" url="$3" kind="$4" bin="$5"
  local dir="$root/$name-$version-$arch"
  if [[ ! -x "$dir/$bin" ]]; then
    local tmp
    tmp="$(mktemp -d)"
    fetch "$url" "${SHA[$name-$arch]}" "$tmp/download"
    mkdir -p "$dir.partial"
    case "$kind" in
      zip) unzip_to "$tmp/download" "$dir.partial" ;;
      tgz) tar -xzf "$tmp/download" -C "$dir.partial" "$bin" ;;
      raw) cp "$tmp/download" "$dir.partial/$bin" ;;
    esac
    chmod 0755 "$dir.partial/$bin"
    rm -rf "$tmp" "$dir"
    mv "$dir.partial" "$dir"
  fi
  add_to_path "$dir"
}

# install_python_tool NAME REQUIREMENTS_FILE: its own virtual environment, hashes required,
# wheels only (nothing is compiled on the agent), and --no-deps: the locked file already
# lists every package, including versions forced past an upstream pin to fix an advisory
# (tools/ci/*-overrides.txt), so pip must not re-resolve them.
install_python_tool() {
  local name="$1" reqs="$2"
  local stamp
  stamp="$(sha256sum "$reqs" | cut -c1-12)"
  local dir="$root/$name-$stamp-$arch"
  if [[ ! -x "$dir/bin/$name" ]]; then
    rm -rf "$dir"
    python3 -m venv "$dir"
    "$dir/bin/pip" install --quiet --disable-pip-version-check --no-cache-dir \
      --require-hashes --only-binary :all: --no-deps -r "$reqs"
  fi
  add_to_path "$dir/bin"
}

# install_slsec: SterlingLine's own checks (tools/slsec). Its pinned dependencies go into a
# cached virtual environment; a small `slsec` command runs the checkout's own source with
# them, so the code under review is what runs, and nothing is built on the agent.
install_slsec() {
  local reqs="$here/../slsec/requirements.txt"
  local stamp
  stamp="$(sha256sum "$reqs" | cut -c1-12)"
  local dir="$root/slsec-$stamp-$arch"
  if [[ ! -x "$dir/venv/bin/python" ]]; then
    rm -rf "$dir"
    python3 -m venv "$dir/venv"
    "$dir/venv/bin/pip" install --quiet --disable-pip-version-check --no-cache-dir \
      --require-hashes --only-binary :all: --no-deps -r "$reqs"
  fi
  mkdir -p "$dir/shim"
  cat > "$dir/shim/slsec" <<SHIM
#!/bin/sh
# Runs slsec from the current checkout (or \$SLSEC_SRC) with its pinned dependencies.
src="\${SLSEC_SRC:-\$(git rev-parse --show-toplevel 2>/dev/null)/tools/slsec/src}"
PYTHONPATH="\$src" exec "$dir/venv/bin/python" -m slsec "\$@"
SHIM
  chmod 0755 "$dir/shim/slsec"
  add_to_path "$dir/shim"
}

for tool in "$@"; do
  case "$tool" in
    terraform)
      install_binary terraform "$TERRAFORM_VERSION" \
        "https://releases.hashicorp.com/terraform/${TERRAFORM_VERSION}/terraform_${TERRAFORM_VERSION}_linux_${arch}.zip" \
        zip terraform
      # Providers are downloaded once per version and checked against .terraform.lock.hcl.
      export TF_PLUGIN_CACHE_DIR="$root/terraform-plugin-cache"
      mkdir -p "$TF_PLUGIN_CACHE_DIR"
      if in_pipeline; then echo "##vso[task.setvariable variable=TF_PLUGIN_CACHE_DIR]$TF_PLUGIN_CACHE_DIR"; fi
      ;;
    tflint)
      install_binary tflint "$TFLINT_VERSION" \
        "https://github.com/terraform-linters/tflint/releases/download/v${TFLINT_VERSION}/tflint_linux_${arch}.zip" \
        zip tflint
      # The azurerm ruleset is placed where `tflint --init` would put it, so TFLint
      # never downloads code at lint time.
      plugins="$root/tflint-plugins"
      plugin_dir="$plugins/github.com/terraform-linters/tflint-ruleset-azurerm/$TFLINT_AZURERM_VERSION"
      if [[ ! -x "$plugin_dir/tflint-ruleset-azurerm" ]]; then
        tmp="$(mktemp -d)"
        fetch "https://github.com/terraform-linters/tflint-ruleset-azurerm/releases/download/v${TFLINT_AZURERM_VERSION}/tflint-ruleset-azurerm_linux_${arch}.zip" \
          "${SHA[tflint-azurerm-$arch]}" "$tmp/plugin.zip"
        mkdir -p "$plugin_dir"
        unzip_to "$tmp/plugin.zip" "$plugin_dir"
        chmod 0755 "$plugin_dir/tflint-ruleset-azurerm"
        rm -rf "$tmp"
      fi
      export TFLINT_PLUGIN_DIR="$plugins"
      if in_pipeline; then echo "##vso[task.setvariable variable=TFLINT_PLUGIN_DIR]$plugins"; fi
      ;;
    conftest)
      conftest_arch=$([[ $arch == amd64 ]] && echo x86_64 || echo arm64)
      install_binary conftest "$CONFTEST_VERSION" \
        "https://github.com/open-policy-agent/conftest/releases/download/v${CONFTEST_VERSION}/conftest_${CONFTEST_VERSION}_Linux_${conftest_arch}.tar.gz" \
        tgz conftest
      ;;
    opa)
      install_binary opa "$OPA_VERSION" \
        "https://github.com/open-policy-agent/opa/releases/download/v${OPA_VERSION}/opa_linux_${arch}_static" \
        raw opa
      ;;
    gitleaks)
      gitleaks_arch=$([[ $arch == amd64 ]] && echo x64 || echo arm64)
      install_binary gitleaks "$GITLEAKS_VERSION" \
        "https://github.com/gitleaks/gitleaks/releases/download/v${GITLEAKS_VERSION}/gitleaks_${GITLEAKS_VERSION}_linux_${gitleaks_arch}.tar.gz" \
        tgz gitleaks
      ;;
    checkov) install_python_tool checkov "$here/checkov-requirements.txt" ;;
    semgrep) install_python_tool semgrep "$here/semgrep-requirements.txt" ;;
    slsec) install_slsec ;;
    *) echo "Unknown tool: $tool" >&2; exit 1 ;;
  esac
done
