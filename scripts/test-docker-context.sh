#!/usr/bin/env bash
# Validate the repository's exact .dockerignore with a real Docker build.
set -euo pipefail
repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
temp="$(mktemp -d)"
trap 'rm -rf -- "$temp"' EXIT
context="$temp/context"
result="$temp/result"
mkdir -p "$context/nested/deep" "$result"
cp "$repo_root/.dockerignore" "$context/.dockerignore"

# Only synthetic placeholders, never real environment files.
for file in .env .env.local .env.production nested/.env nested/.env.test nested/deep/.env.custom; do
  printf 'DUMMY=fixture\n' > "$context/$file"
done
printf 'normal file\n' > "$context/keep.txt"
printf 'nested normal file\n' > "$context/nested/deep/keep.txt"

DOCKER_BUILDKIT=1 docker build --no-cache --network=none \
  --output "type=local,dest=$result" -f - "$context" <<'DOCKERFILE'
FROM scratch
COPY . /
DOCKERFILE

for file in .env .env.local .env.production nested/.env nested/.env.test nested/deep/.env.custom; do
  if [[ -e "$result/$file" ]]; then
    printf 'Unexpected environment file in Docker build: %s\n' "$file" >&2
    exit 1
  fi
done
test -f "$result/keep.txt"
test -f "$result/nested/deep/keep.txt"
printf 'Docker context check passed: six environment fixtures excluded; two ordinary files preserved.\n'
