#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$( cd -- "$( dirname -- "${BASH_SOURCE[0]}" )" &> /dev/null && pwd )"
IMAGE_TAG="emrea/franka"
CONTAINER_NAME="franka_root"

DOCKER_OPTIONS=()
DOCKER_OPTIONS+=("-it")
DOCKER_OPTIONS+=("--name" "$CONTAINER_NAME")
DOCKER_OPTIONS+=("--net=host")
DOCKER_OPTIONS+=("--gpus=all")
DOCKER_OPTIONS+=("-e" "DISPLAY=$DISPLAY")
DOCKER_OPTIONS+=("-e" "SDL_VIDEODRIVER=x11")
DOCKER_OPTIONS+=("-v" "/tmp/.X11-unix:/tmp/.X11-unix:rw")
DOCKER_OPTIONS+=("-v" "$SCRIPT_DIR/../:/root/$(basename "$(readlink -f "$SCRIPT_DIR/..")")")
DOCKER_OPTIONS+=("-v" "$HOME/.Xauthority:/root/.Xauthority:ro")
DOCKER_OPTIONS+=("-v" "/mnt/:/mnt/hostmnt:rw")
DOCKER_OPTIONS+=("-v" "/dev:/dev")
DOCKER_OPTIONS+=("--shm-size" "32G")
DOCKER_OPTIONS+=("--privileged")
DOCKER_OPTIONS+=("--cap-add=sys_nice")
DOCKER_OPTIONS+=("--ulimit" "memlock=-1:-1")
DOCKER_OPTIONS+=("--ulimit" "rtprio=99")

# map cameras if present
for cam in /dev/video*; do
  [[ -e "$cam" ]] && DOCKER_OPTIONS+=("--device=$cam")
done

# remove old container if restarting
if [ "${1:-}" = "restart" ]; then
  docker rm -f "$CONTAINER_NAME" >/dev/null 2>&1 || true
fi

if ! docker ps -q -f name="^${CONTAINER_NAME}$" >/dev/null | grep -q .; then
  if docker ps -aq -f name="^${CONTAINER_NAME}$" | grep -q .; then
    echo "Resuming container"
    docker start "$CONTAINER_NAME" >/dev/null
    docker exec -it "$CONTAINER_NAME" /entrypoint.sh
  else
    echo "Running new container"
    docker run "${DOCKER_OPTIONS[@]}" "$IMAGE_TAG"
  fi
else
  echo "Attaching to existing container"
  docker exec -it "$CONTAINER_NAME" /entrypoint.sh
fi
