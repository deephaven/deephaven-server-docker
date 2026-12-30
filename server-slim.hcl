group "default" {
    targets = [
        "server-slim"
    ]
}

# -------------------------------------

variable "REPO_PREFIX" {
    default = "deephaven/"
}

variable "SERVER_SLIM_PREFIX" {
    default = "server-slim"
}

variable "CACHE_PREFIX" {
    default = "deephaven-server-docker-"
}

variable "DEEPHAVEN_SOURCES" {
    // "released" means that the build will use the released sources - tar from GitHub
    // "custom" means that the builder will provide the tar file
    default = "released"
}

variable "DEEPHAVEN_VERSION" {
    default = "43.3"
}

variable "GIT_REVISION" {
    default = ""
}

variable "OPENJDK_VERSION" {
    default = "25"
}

variable "UBUNTU_VERSION" {
    default = "26.04"
}

variable "GRPC_HEALTH_PROBE_VERSION" {
    default = "0.4.62"
}

variable "TAG" {
    default = "latest"
}

// Only applies when TAG is "latest" (a release build). The ${DEEPHAVEN_VERSION} tag is always
// pushed, but the "latest" tag is only pushed when LATEST is true. release-ci.yml sets it to whether
// DEEPHAVEN_VERSION is the highest released version, so a patch release on an older line does not
// move "latest".
variable "LATEST" {
    default = false
}

variable "RELEASE" {
    default = false
}

variable "MULTI_ARCH" {
    default = false
}

variable "GITHUB_ACTIONS" {
    default = false
}

// Due to our nightly builds, setting a build timestamp for org.opencontainers.image.created would
// cause a new image manifest to be created every night, which is something we don't want unless
// the base image has been updated.
// variable "BUILD_TIMESTAMP" {
//     default = "${timestamp()}"
// }

# -------------------------------------

target "server-slim" {
    context = "contexts/server-slim/"
    tags = [
        notequal("latest", TAG) || LATEST ? "${REPO_PREFIX}${SERVER_SLIM_PREFIX}:${TAG}" : "",
        equal("latest", TAG) ? "${REPO_PREFIX}${SERVER_SLIM_PREFIX}:${DEEPHAVEN_VERSION}" : ""
    ]
    args = {
        DEEPHAVEN_VERSION = DEEPHAVEN_VERSION
        GIT_REVISION = GIT_REVISION
        OPENJDK_VERSION = OPENJDK_VERSION
        UBUNTU_VERSION = UBUNTU_VERSION
        GRPC_HEALTH_PROBE_VERSION = GRPC_HEALTH_PROBE_VERSION
        DEEPHAVEN_SOURCES = DEEPHAVEN_SOURCES
    }
    cache-from = [
        GITHUB_ACTIONS ? "type=gha,scope=${CACHE_PREFIX}" : ""
    ]
    cache-to = [
        GITHUB_ACTIONS && RELEASE ? "type=gha,mode=max,scope=${CACHE_PREFIX}" : ""
    ]
    platforms = [
        MULTI_ARCH || RELEASE ? "linux/amd64" : "",
        MULTI_ARCH || RELEASE ? "linux/arm64" : "",
    ]
    output = [
        RELEASE ? "type=registry" : ""
    ]
}

# -------------------------------------
