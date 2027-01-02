#!/usr/bin/env bash
# F05: pin every base and service image to the digest its tag points to today.
# A tag such as python:3.12-slim can be moved to different content at any time; a
# digest (sha256:...) cannot. Run again to move every pin to the current digest
# (that is how image updates are taken, reviewed in the diff and committed).
# Needs Docker running and network access to the registries.
set -euo pipefail
cd "$(dirname "$0")/.."

# With no arguments every file below is re-pinned; name files to pin only those, e.g.
#   scripts/pin-images.sh lab/agent/Dockerfile lab/buildkit/buildkitd.yaml
FILES=(services/api/Dockerfile services/worker/Dockerfile services/web/Dockerfile docker-compose.yml
       lab/agent/Dockerfile lab/buildkit/buildkitd.yaml)
if [[ $# -gt 0 ]]; then FILES=("$@"); fi

python3 - "${FILES[@]}" <<'PY'
import re, subprocess, sys

FROM = re.compile(r"^(FROM\s+)(\S+)(.*)$")
IMAGE = re.compile(r"^(\s*image:\s*)(\S+)(.*)$")
cache = {}

def digest(ref: str) -> str:
    if ref not in cache:
        out = subprocess.run(["docker", "buildx", "imagetools", "inspect", ref],
                             capture_output=True, text=True)
        if out.returncode != 0:
            sys.exit(f"cannot resolve {ref}: {out.stderr.strip()}")
        found = re.search(r"^Digest:\s+(sha256:[0-9a-f]{64})\s*$", out.stdout, re.M)
        if not found:
            sys.exit(f"no digest in the registry's answer for {ref}")
        cache[ref] = found.group(1)
    return cache[ref]

for path in sys.argv[1:]:
    lines = open(path).read().splitlines(keepends=True)
    changed = 0
    for i, line in enumerate(lines):
        m = FROM.match(line) or IMAGE.match(line)
        if not m:
            continue
        ref = m.group(2).split("@")[0]          # drop any old pin
        new = f"{ref}@{digest(ref)}"
        if new != m.group(2):
            lines[i] = f"{m.group(1)}{new}{m.group(3)}\n"
            changed += 1
        print(f"{path}: {ref} -> {cache[ref][:19]}...")
    open(path, "w").write("".join(lines))
PY
echo "Done. Review with: git diff --stat"
