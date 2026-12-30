#!/usr/bin/env bash
# Merges the arch-suffixed images pushed by deploy_docker.sh into canonical
# multi-arch manifests (e.g. nrel/openstudio:3.11.0-amd64 + -arm64 -> :3.11.0).
# Requires docker buildx (bundled with Docker CLI 19.03+, enabled via
# docker/setup-buildx-action in CI).
#
# Required env: DOCKER_USER, DOCKER_PASS, OPENSTUDIO_VERSION, OPENSTUDIO_VERSION_EXT,
#   AMD64_DIGEST, ARM64_DIGEST (from deploy_docker.sh)
# Optional env: DOCKER_MANUAL_IMAGE_TAG
set -euo pipefail

source "$(dirname "$0")/get_image_tags.sh"

if [ "${IMAGETAG}" == "skip" ] || [ -n "${GITHUB_BASE_REF:-}" ]; then
    echo "Nothing to merge - not on a deployable branch"
    exit 0
fi

echo "$DOCKER_PASS" | docker login -u "$DOCKER_USER" --password-stdin

TAGS=(-t "${DOCKER_REPO}:${IMAGETAG}")
# Only update 'latest' if this is a stable release (no extension)
if [ -z "${OPENSTUDIO_VERSION_EXT}" ]; then
    TAGS+=(-t "${DOCKER_REPO}:latest")
fi

# Use digests, not tags: a rerun must not pick up images that another run pushed.
docker buildx imagetools create "${TAGS[@]}" \
    "${DOCKER_REPO}@${AMD64_DIGEST}" \
    "${DOCKER_REPO}@${ARM64_DIGEST}"

echo "Done merging multi-arch manifests for ${IMAGETAG}"
