# syntax=docker/dockerfile:1.4

ARG OPENJDK_VERSION
ARG UBUNTU_VERSION

# -------------------------------------

FROM docker.io/library/azul-zulu:${OPENJDK_VERSION} as openjdk
ARG OPENJDK_VERSION
# Safety check: the final image hard-codes JAVA_HOME as /usr/lib/jvm/zulu${OPENJDK_VERSION}, so fail the
# build if the azul-zulu image doesn't provide that same JAVA_HOME (and a working JDK there).
RUN \
    set -eux; \
    expected="/usr/lib/jvm/zulu${OPENJDK_VERSION}"; \
    [ "${JAVA_HOME}" = "${expected}" ] || { echo "Unexpected JAVA_HOME='${JAVA_HOME}', expected '${expected}'" >&2; exit 1; }; \
    "${expected}/bin/java" -version

# -------------------------------------

FROM docker.io/ubuntu:${UBUNTU_VERSION} as os-bits
ARG DEBIAN_FRONTEND="noninteractive"
ARG TARGETARCH
ARG UBUNTU_VERSION
RUN \
    --mount=type=cache,target=/var/cache/apt,sharing=locked,id=apt-cache-${TARGETARCH}-${UBUNTU_VERSION} \
    --mount=type=cache,target=/var/lib/apt,sharing=locked,id=apt-lib-${TARGETARCH}-${UBUNTU_VERSION} \
    set -eux; \
    rm -f /etc/apt/apt.conf.d/docker-clean; \
    echo 'Binary::apt::APT::Keep-Downloaded-Packages "true";' | tee /etc/apt/apt.conf.d/keep-cache; \
    apt-get -qq update; \
    # fontconfig necessary until https://github.com/deephaven/deephaven-core/issues/3330 is fixed
    apt-get -qq -y --no-install-recommends install \
        liblzo2-2 \
        tzdata \
        ca-certificates \
        locales \
        fontconfig \
        ; \
    echo "en_US.UTF-8 UTF-8" >> /etc/locale.gen; \
    locale-gen en_US.UTF-8
ENV \
    LANG='en_US.UTF-8' \
    LANGUAGE='en_US:en' \
    LC_ALL='en_US.UTF-8'
LABEL \
    io.deephaven.server.ubuntu.version="${UBUNTU_VERSION}" \
    org.opencontainers.image.vendor="Deephaven Data Labs" \
    org.opencontainers.image.licenses="Deephaven Community License Agreement 1.0" \
    org.opencontainers.image.authors="developers@deephaven.io" \
    org.opencontainers.image.base.name="docker.io/ubuntu:${UBUNTU_VERSION}" \
    org.opencontainers.image.source="https://github.com/deephaven/deephaven-server-docker" \
    org.opencontainers.image.url="https://github.com/deephaven/deephaven-server-docker"

# -------------------------------------

FROM os-bits as libpython-bits
ARG DEBIAN_FRONTEND="noninteractive"
ARG TARGETARCH
ARG UBUNTU_VERSION
ARG PYTHON_VERSION
# "ubuntu" installs python from the Ubuntu archive; "deadsnakes" additionally enables
# https://launchpad.net/~deadsnakes/+archive/ubuntu/ppa for versions Ubuntu doesn't ship.
ARG PYTHON_SOURCE="ubuntu"
RUN \
    --mount=type=bind,source=deadsnakes.asc,target=/tmp/deadsnakes.asc \
    --mount=type=cache,target=/var/cache/apt,sharing=locked,id=apt-cache-${TARGETARCH}-${UBUNTU_VERSION} \
    --mount=type=cache,target=/var/lib/apt,sharing=locked,id=apt-lib-${TARGETARCH}-${UBUNTU_VERSION} \
    set -eux; \
    case "${PYTHON_SOURCE}" in \
        ubuntu) ;; \
        deadsnakes) \
            install -D -m 644 /tmp/deadsnakes.asc /etc/apt/keyrings/deadsnakes.asc; \
            . /etc/os-release; \
            printf '%s\n' \
                'Types: deb' \
                'URIs: https://ppa.launchpadcontent.net/deadsnakes/ppa/ubuntu' \
                "Suites: ${VERSION_CODENAME}" \
                'Components: main' \
                'Signed-By: /etc/apt/keyrings/deadsnakes.asc' \
                > /etc/apt/sources.list.d/deadsnakes.sources; \
            ;; \
        *) echo "Unknown PYTHON_SOURCE: ${PYTHON_SOURCE}" >&2; exit 1 ;; \
    esac; \
    apt-get -qq update; \
    apt-get -qq -y --no-install-recommends install \
        libpython${PYTHON_VERSION} \
        python${PYTHON_VERSION} \
        python${PYTHON_VERSION}-venv
LABEL \
    io.deephaven.server.python.version="${PYTHON_VERSION}" \
    io.deephaven.server.python.source="${PYTHON_SOURCE}"

# -------------------------------------

# This stage is done later to help with earlier layer cacheability
FROM libpython-bits as custom-bits
ARG DEBIAN_FRONTEND="noninteractive"
ARG TARGETARCH
ARG UBUNTU_VERSION

# curl is necessary for some kafka integration testing
# unixodbc, odbc-postgresql for postgres integration testing
RUN \
    --mount=type=cache,target=/var/cache/apt,sharing=locked,id=apt-cache-${TARGETARCH}-${UBUNTU_VERSION} \
    --mount=type=cache,target=/var/lib/apt,sharing=locked,id=apt-lib-${TARGETARCH}-${UBUNTU_VERSION} \
    set -eux; \
    apt-get -qq update; \
    apt-get -qq -y --no-install-recommends install curl unixodbc odbc-postgresql

# -------------------------------------

FROM custom-bits as venv-bits
ARG PYTHON_VERSION
ARG REQUIREMENTS_TYPE
RUN \
    --mount=type=bind,source=requirements.txt,target=requirements.txt \
    --mount=type=bind,source=type/${REQUIREMENTS_TYPE}/requirements.txt,target=requirements-2.txt \
    --mount=type=bind,source=requirements-optional.txt,target=requirements-optional.txt \
    --mount=type=cache,target=/root/.cache/pip,sharing=locked \
    set -eux; \
    mkdir -p /opt/deephaven; \
    python${PYTHON_VERSION} -m venv /opt/deephaven/venv; \
    /opt/deephaven/venv/bin/pip install --upgrade pip setuptools; \
    /opt/deephaven/venv/bin/pip install --only-binary=:all: --find-links /wheels -r requirements.txt -r requirements-2.txt -r requirements-optional.txt
ENV \
    VIRTUAL_ENV="/opt/deephaven/venv" \
    PATH="/opt/deephaven/venv/bin:${PATH}"
LABEL \
    io.deephaven.server.python.requirements.type="${REQUIREMENTS_TYPE}"

# -------------------------------------

FROM venv-bits as openjdk-bits
ARG OPENJDK_VERSION
# Zulu installs into an arch-specific directory plus a version symlink (e.g. zulu25 -> zulu25-ca-amd64);
# copy the whole directory to keep both, and use the same JAVA_HOME as the azul-zulu image.
COPY --link --from=openjdk /usr/lib/jvm /usr/lib/jvm
ENV \
    JAVA_HOME="/usr/lib/jvm/zulu${OPENJDK_VERSION}" \
    PATH="/usr/lib/jvm/zulu${OPENJDK_VERSION}/bin:${PATH}"
LABEL \
    io.deephaven.server.java.version="${OPENJDK_VERSION}" \
    io.deephaven.server.java.base.name="docker.io/library/azul-zulu:${OPENJDK_VERSION}"

# -------------------------------------

FROM openjdk-bits as grpc-health-probe-bits
ARG GRPC_HEALTH_PROBE_VERSION
ADD --link --chmod=755 \
    https://github.com/grpc-ecosystem/grpc-health-probe/releases/download/v${GRPC_HEALTH_PROBE_VERSION}/grpc_health_probe-linux-${TARGETARCH} \
    /opt/grpc_health_probe/grpc_health_probe
LABEL \
    io.deephaven.server.grpc-health-probe.version="${GRPC_HEALTH_PROBE_VERSION}"

# -------------------------------------

FROM grpc-health-probe-bits as server-base
LABEL \
    io.deephaven.image.type="server-base" \
    org.opencontainers.image.title="Deephaven Server Base" \
    org.opencontainers.image.description="Deephaven Server Base"
