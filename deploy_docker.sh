#!/usr/bin/env bash
# Tags the locally-built image and pushes it.
#
# With DEPLOY_ARCH (amd64|arm64): pushes only the arch-suffixed tag. The final tags
# are created later by merge_manifests.sh.
# Without it: pushes the final tags directly. manual_installer_test.yml builds amd64
# only and relies on this to update nrel/openstudio:develop every night.
#
# Required env: DOCKER_USER, DOCKER_PASS, OPENSTUDIO_VERSION, OPENSTUDIO_VERSION_EXT
# Optional env: DEPLOY_ARCH, DOCKER_MANUAL_IMAGE_TAG
set -euo pipefail

source "$(dirname "$0")/get_image_tags.sh"

# GITHUB_BASE_REF is only set on Pull Request events. Do not build those
if [ "${IMAGETAG}" == "skip" ] || [ -n "${GITHUB_BASE_REF:-}" ]; then
    echo "Not on a deployable branch, this is a pull request or has been explicitly skipped"
    exit 0
fi

if [ -n "${DEPLOY_ARCH:-}" ]; then
    TAGS=("${IMAGETAG}-${DEPLOY_ARCH}")
else
    TAGS=("${IMAGETAG}")
    if [ "${GITHUB_REF}" == "refs/heads/develop" ] && [ "${IMAGETAG}" != "develop" ]; then
        TAGS+=("develop")
    fi
    # Only update 'latest' if this is a stable release (no extension)
    if [ -z "${OPENSTUDIO_VERSION_EXT}" ]; then
        TAGS+=("latest")
    fi
fi

echo "$DOCKER_PASS" | docker login -u "$DOCKER_USER" --password-stdin

for tag in "${TAGS[@]}"; do
    echo "Tagging image as ${tag} and pushing to ${DOCKER_REPO}"
    docker tag openstudio:latest "${DOCKER_REPO}:${tag}"
    # Pass on this image's digest, because a later run can move the tag.
    DIGEST=$(docker push "${DOCKER_REPO}:${tag}" | tee /dev/stderr | sed -n 's/.*digest: \(sha256:[0-9a-f]*\).*/\1/p')
    [ -n "${DIGEST}" ] || { echo "ERROR: docker push did not report a digest" >&2; exit 1; }
done
if [ -n "${DEPLOY_ARCH:-}" ]; then
    echo "${DEPLOY_ARCH}_digest=${DIGEST}" >> "${GITHUB_OUTPUT:-/dev/null}"
fi
