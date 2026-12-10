#!/bin/sh
# Publica la imagen de MiniMausBot en GHCR a partir de una imagen local.
#
#   ./publish-image.sh openmausbot:v0.1.200-cos-r3 v0.1.200-merk
#
# Requiere: docker con sesión en ghcr.io (docker login ghcr.io -u pepeneif)
# y que la imagen exista en el equipo donde se corre. Sube ~2.2 GB.
set -eu
SRC=${1:-}
TAG=${2:-}
[ -n "$SRC" ] && [ -n "$TAG" ] || { echo "uso: $0 <imagen-local> <tag>"; exit 2; }
DST=ghcr.io/pepeneif/omb-propio-merkle:$TAG

docker image inspect "$SRC" >/dev/null 2>&1 || { echo "no existe $SRC"; exit 1; }
docker tag "$SRC" "$DST"
docker push "$DST"
printf '\nPublicada: %s\n' "$DST"
printf 'Para usarla: MINIMAUSBOT_IMAGE=%s\n' "$DST"
