#!/usr/bin/env bash
# Rollback: menukar tag 'current' dan 'previous' pada image di registry.
# Release lama tidak dihapus; hanya penunjuk 'current' yang dipindahkan.
#
# Variabel lingkungan:
#   IMAGE          wajib. Contoh: ghcr.io/username/cicd-dag-sales-practicum
#   REGISTRY_PUSH  1 (default) = pull/push ke registry; 0 = hanya lokal
set -Eeuo pipefail

: "${IMAGE:?Variabel IMAGE wajib diisi, contoh: ghcr.io/user/repo}"
REGISTRY_PUSH="${REGISTRY_PUSH:-1}"
REVISION_LABEL='{{ index .Config.Labels "org.opencontainers.image.revision" }}'

if [[ "$REGISTRY_PUSH" == "1" ]]; then
  docker pull "$IMAGE:previous" >/dev/null 2>&1 || true
  docker pull "$IMAGE:current" >/dev/null 2>&1 || true
fi

if ! docker image inspect "$IMAGE:previous" >/dev/null 2>&1; then
  echo "Release sebelumnya tidak ditemukan: $IMAGE:previous" >&2
  echo "Rollback butuh minimal dua deployment yang berhasil." >&2
  exit 1
fi

PREVIOUS_REV="$(docker image inspect --format "$REVISION_LABEL" "$IMAGE:previous")"
echo "Sebelum rollback:"
echo "  current : $(docker image inspect --format "$REVISION_LABEL" "$IMAGE:current" 2>/dev/null || echo '-')"
echo "  previous: $PREVIOUS_REV"

# Tukar current <-> previous (seperti rollback.sh pada versi symlink).
docker tag "$IMAGE:current" "$IMAGE:rollback-tmp" 2>/dev/null || true
docker tag "$IMAGE:previous" "$IMAGE:current"
if docker image inspect "$IMAGE:rollback-tmp" >/dev/null 2>&1; then
  docker tag "$IMAGE:rollback-tmp" "$IMAGE:previous"
  docker rmi "$IMAGE:rollback-tmp" >/dev/null
fi

echo "==> Verifikasi image hasil rollback"
docker run --rm "$IMAGE:current"

if [[ "$REGISTRY_PUSH" == "1" ]]; then
  docker push "$IMAGE:current"
  docker push "$IMAGE:previous"
fi

echo "Rollback selesai."
echo "Current : $(docker image inspect --format "$REVISION_LABEL" "$IMAGE:current")"
echo "Previous: $(docker image inspect --format "$REVISION_LABEL" "$IMAGE:previous")"
