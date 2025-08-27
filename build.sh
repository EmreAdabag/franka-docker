#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$( cd -- "$( dirname -- "${BASH_SOURCE[0]}" )" &> /dev/null && pwd )"
IMAGE_TAG="emrea/franka"   # <— pick a stable tag you control

docker build \
  -t "$IMAGE_TAG" \
  -f "$SCRIPT_DIR/container.Dockerfile" \
  --build-arg USER_ID="$(id -u)" \
  --build-arg USER_NAME="$(whoami)" \
  "$SCRIPT_DIR"

echo "Built $IMAGE_TAG"

