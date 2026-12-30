#!/usr/bin/env bash
set -euo pipefail

# Register a macOS ARM64 self-hosted GitHub Actions runner for a repository.
# Usage: ./scripts/add-mac-runner.sh <owner/repo> [runner-name]
# Requires: gh CLI authenticated with repo admin scope.

REPO="${1:?Usage: $0 <owner/repo> [runner-name]}"
REPO_NAME="${REPO##*/}"
HOST_TAG="$(scutil --get LocalHostName 2>/dev/null || hostname -s)"
RUNNER_NAME="${2:-${HOST_TAG}-${REPO_NAME}}"
RUNNER_DIR="${HOME}/actions-runners/${REPO_NAME}"
CACHE_DIR="${HOME}/.cache/actions-runner"

mkdir -p "$CACHE_DIR" "$(dirname "$RUNNER_DIR")"

if [ ! -d "$RUNNER_DIR" ]; then
  TAG="$(gh api repos/actions/runner/releases/latest --jq '.tag_name')"
  VER="${TAG#v}"
  TARBALL="${CACHE_DIR}/actions-runner-osx-arm64-${VER}.tar.gz"
  if [ ! -f "$TARBALL" ]; then
    echo "Downloading actions-runner ${VER} (osx-arm64)..."
    curl -fsSL -o "$TARBALL" \
      "https://github.com/actions/runner/releases/download/${TAG}/actions-runner-osx-arm64-${VER}.tar.gz"
  fi
  mkdir -p "$RUNNER_DIR"
  tar xzf "$TARBALL" -C "$RUNNER_DIR"
fi

TOKEN="$(gh api -X POST "repos/${REPO}/actions/runners/registration-token" --jq '.token')"

cd "$RUNNER_DIR"
if [ -f .service ]; then
  ./svc.sh stop || true
  ./svc.sh uninstall || true
fi

./config.sh \
  --url "https://github.com/${REPO}" \
  --token "$TOKEN" \
  --name "$RUNNER_NAME" \
  --labels "self-hosted,macOS,ARM64" \
  --unattended \
  --replace

./svc.sh install
./svc.sh start
./svc.sh status
echo "Runner '${RUNNER_NAME}' registered for ${REPO} in ${RUNNER_DIR}"
