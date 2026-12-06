#!/usr/bin/env bash
# Deploy satu release DAG sebagai image Docker.
#
# Konsep (setara dengan release directory + symlink pada desain VM):
#   tag <commit>-<run-id> = release permanen (tidak pernah ditimpa)
#   tag current           = release aktif
#   tag previous          = release aktif sebelumnya (target rollback)
#
# Variabel lingkungan:
#   IMAGE          wajib. Contoh: ghcr.io/username/cicd-dag-sales-practicum
#   GITHUB_SHA     commit yang di-deploy (default: git rev-parse HEAD)
#   GITHUB_RUN_ID  ID run workflow (default: local-<timestamp>)
#   GIT_REPO_URL   URL repository, untuk label image (opsional)
#   BASE_IMAGE     image dasar (opsional, default python:3.11-slim)
#   REGISTRY_PUSH  1 (default) = pull/push ke registry; 0 = hanya lokal
set -Eeuo pipefail

: "${IMAGE:?Variabel IMAGE wajib diisi, contoh: ghcr.io/user/repo}"
REGISTRY_PUSH="${REGISTRY_PUSH:-1}"
COMMIT="${GITHUB_SHA:-$(git rev-parse HEAD)}"
RUN_ID="${GITHUB_RUN_ID:-local-$(date +%Y%m%d%H%M%S)}"
GIT_REPO_URL="${GIT_REPO_URL:-}"
PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
RELEASE_TAG="${COMMIT:0:12}-${RUN_ID}"
RELEASE_IMAGE="$IMAGE:$RELEASE_TAG"
REVISION_LABEL='{{ index .Config.Labels "org.opencontainers.image.revision" }}'

if [[ ! -d "$PROJECT_DIR/dags" || ! -d "$PROJECT_DIR/src" ]]; then
  echo "Direktori dags/ atau src/ tidak ditemukan." >&2
  exit 1
fi

echo "==> Build image release: $RELEASE_IMAGE"
docker build \
  --build-arg "GIT_COMMIT=$COMMIT" \
  --build-arg "GIT_REPO_URL=$GIT_REPO_URL" \
  ${BASE_IMAGE:+--build-arg "BASE_IMAGE=$BASE_IMAGE"} \
  -t "$RELEASE_IMAGE" \
  "$PROJECT_DIR"

echo "==> Smoke test image (file wajib dan eksekusi DAG)"
docker run --rm --entrypoint sh "$RELEASE_IMAGE" -c \
  'test -s dags/sales_daily_dag.py && test -s src/sales_transform.py && test -s data/sales.csv'
docker run --rm "$RELEASE_IMAGE"

# Simpan release aktif saat ini sebagai 'previous' (kecuali commit yang sama).
if [[ "$REGISTRY_PUSH" == "1" ]]; then
  docker pull "$IMAGE:current" >/dev/null 2>&1 || true
fi
if docker image inspect "$IMAGE:current" >/dev/null 2>&1; then
  OLD_REVISION="$(docker image inspect --format "$REVISION_LABEL" "$IMAGE:current")"
  if [[ "$OLD_REVISION" != "$COMMIT" ]]; then
    docker tag "$IMAGE:current" "$IMAGE:previous"
    echo "==> previous = release aktif sebelumnya (commit ${OLD_REVISION:0:12})"
  else
    echo "==> current sudah berasal dari commit yang sama; previous tidak diubah"
  fi
else
  echo "==> Belum ada release sebelumnya (deployment pertama)"
fi

docker tag "$RELEASE_IMAGE" "$IMAGE:current"

if [[ "$REGISTRY_PUSH" == "1" ]]; then
  echo "==> Push ke registry"
  docker push "$RELEASE_IMAGE"
  if docker image inspect "$IMAGE:previous" >/dev/null 2>&1; then
    docker push "$IMAGE:previous"
  fi
  docker push "$IMAGE:current"
fi

echo "Deployment berhasil."
echo "Commit : $COMMIT"
echo "Release: $RELEASE_IMAGE"
echo "Current: $IMAGE:current"
