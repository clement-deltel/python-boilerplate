# Using uv in Docker: https://docs.astral.sh/uv/guides/integration/docker
# Instructions creating a new layer: ADD, COPY, RUN

# https://github.com/astral-sh/uv/pkgs/container/uv
ARG UV_VERSION=0.13.10
# Supported types: python3.14-dhi (Docker Hardened Image), python3.14-trixie-slim, trixie-slim
ARG UV_TYPE=trixie-slim

# https://hub.docker.com/_/debian
ARG DEBIAN_VERSION=trixie-slim

# https://github.com/GoogleContainerTools/distroless
ARG DISTROLESS_DEBIAN_VERSION=13

# https://hub.docker.com/hardened-images/catalog/dhi/python/images
ARG DHI_DEBIAN_VERSION=13
ARG DHI_PYTHON_VERSION=3.14.10

# ---------------------------------------------------------------------------- #
#               ------- UV Binary ------
# ---------------------------------------------------------------------------- #
FROM ghcr.io/astral-sh/uv:${UV_VERSION}-${UV_TYPE} AS uv

# ---------------------------------------------------------------------------- #
#               ------- Build Application ------
# ---------------------------------------------------------------------------- #
FROM ghcr.io/astral-sh/uv:${UV_VERSION}-${UV_TYPE} AS builder

# Not persisted into the builder image
ARG PYTHON_VERSION=3.14.10

# Ensure that all commands within the Dockerfile compile bytecode
ENV UV_COMPILE_BYTECODE=1
# Cache mount used to improve performance across builds
ENV UV_LINK_MODE=copy
# Configure the Python directory so it is consistent
ENV UV_PYTHON_INSTALL_DIR=/python
# Only use the managed Python version
ENV UV_PYTHON_PREFERENCE=only-managed

# Set working directory to the `app` directory
WORKDIR /app

# Install Python before the application for caching
RUN uv python install ${PYTHON_VERSION} && \
# Solve CVEs
# msgpack: GHSA-6v7p-g79w-8964 (HIGH)
# setuptools: CVE-2025-47273 (HIGH)
# urllib3: CVE-2026-97687 (HIGH), CVE-2026-97689 (HIGH)
    uv pip uninstall --break-system-packages --system pip

# Install dependencies
RUN --mount=type=cache,target=/root/.cache/uv \
    --mount=type=bind,source=uv.lock,target=uv.lock \
    --mount=type=bind,source=pyproject.toml,target=pyproject.toml \
    uv sync --frozen --no-default-groups --no-install-project

# Copy application code into the image
COPY . .

# Install application
RUN --mount=type=cache,target=/root/.cache/uv \
    uv sync --frozen --no-default-groups --no-editable

# ---------------------------------------------------------------------------- #
#               ------- Production Application ------
# ---------------------------------------------------------------------------- #
FROM docker.io/library/debian:${DEBIAN_VERSION} AS production

# https://github.com/opencontainers/image-spec/blob/main/annotations.md
LABEL org.opencontainers.image.title="app-name"
LABEL org.opencontainers.image.description="app-description"
LABEL org.opencontainers.image.authors="Support - support@company.com"
LABEL org.opencontainers.image.vendor="Company Inc."

# Not persisted into the runtime image
ARG DEBIAN_FRONTEND=noninteractive
ARG USER=nonroot
ARG ID=65532
ARG HOME=/app
ARG VIRTUAL_ENV="${HOME}/.venv"
ARG MODE=505

# Place executables in the environment at the front of the path
ENV PATH="${VIRTUAL_ENV}/bin:${PATH}"

# Set working directory
WORKDIR ${HOME}

# Create group, user, and home directory
RUN groupadd --gid ${ID} ${USER} && \
    useradd --create-home --home ${HOME} --uid ${ID} --gid ${ID} ${USER} &&\
# Remove setuid and setgid permissions to prevent privilege escalation
# https://github.com/goodwithtech/dockle/blob/master/CHECKPOINT.md#cis-di-0008
    chmod u-s /usr/bin/su /usr/bin/chsh /usr/bin/mount /usr/bin/chfn \
              /usr/bin/umount /usr/bin/newgrp /usr/bin/passwd /usr/bin/gpasswd && \
    chmod g-s /usr/bin/expiry /usr/sbin/unix_chkpwd /usr/bin/chage

# Copy Python installation and application virtual env from the builder, as well as the healthcheck
COPY --from=builder --chmod=${MODE} /python /python
COPY --from=builder --chmod=${MODE} ${HOME}/.venv ${HOME}/.venv
COPY --chmod=${MODE} docker/healthcheck.py ${HOME}/healthcheck.py

USER ${USER}

HEALTHCHECK --interval=60s --timeout=10s --start-interval=10s --start-period=10s --retries=3 \
    CMD ["python healthcheck.py || exit 1"]

ENTRYPOINT ["app-name"]
EXPOSE 5678

# ---------------------------------------------------------------------------- #
#               ------- Distroless Application ------
# ---------------------------------------------------------------------------- #
FROM gcr.io/distroless/python3-debian${DISTROLESS_DEBIAN_VERSION}:nonroot AS distroless

# https://github.com/opencontainers/image-spec/blob/main/annotations.md
LABEL org.opencontainers.image.title="app-name"
LABEL org.opencontainers.image.description="app-description"
LABEL org.opencontainers.image.authors="Support - support@company.com"
LABEL org.opencontainers.image.vendor="Company Inc."

# Not persisted into the runtime image
ARG USER=nonroot
ARG ID=65532
ARG HOME=/app
ARG VIRTUAL_ENV="${HOME}/.venv"
ARG MODE=505

# Place executables in the environment at the front of the path
ENV PATH="${VIRTUAL_ENV}/bin:${PATH}"

# Set working directory
WORKDIR ${HOME}

# Copy Python installation and application virtual env from the builder, as well as the healthcheck
COPY --from=builder --chmod=${MODE} /python /python
COPY --from=builder --chmod=${MODE} ${HOME}/.venv ${HOME}/.venv
COPY --chmod=${MODE} docker/healthcheck.py ${HOME}/healthcheck.py

USER ${USER}

HEALTHCHECK --interval=60s --timeout=10s --start-interval=10s --start-period=10s --retries=3 \
    CMD ["python healthcheck.py || exit 1"]

ENTRYPOINT ["app-name"]
EXPOSE 5678

# ---------------------------------------------------------------------------- #
#               ------- Build Application - DHI ------
# ---------------------------------------------------------------------------- #
FROM dhi.io/python:${DHI_PYTHON_VERSION}-debian${DHI_DEBIAN_VERSION}-dev AS builder-dhi

COPY --from=uv /usr/local/bin/uv /usr/local/bin/uvx /bin/

# Ensure that all commands within the Dockerfile compile bytecode
ENV UV_COMPILE_BYTECODE=1
# Cache mount used to improve performance across builds
ENV UV_LINK_MODE=copy
# Only use the system Python version
ENV UV_PYTHON_PREFERENCE=only-system
ENV UV_PYTHON_DOWNLOADS=never

# Set working directory to the `app` directory
WORKDIR /app

# Install dependencies
RUN --mount=type=cache,target=/root/.cache/uv \
    --mount=type=bind,source=uv.lock,target=uv.lock \
    --mount=type=bind,source=pyproject.toml,target=pyproject.toml \
    uv sync --frozen --group cve --no-default-groups --no-install-project

# Copy application code into the image
COPY . .

# Install application
RUN --mount=type=cache,target=/root/.cache/uv \
    uv sync --frozen --group cve --no-default-groups --no-editable

# ---------------------------------------------------------------------------- #
#               ------- Docker Hardened Application ------
# ---------------------------------------------------------------------------- #
FROM dhi.io/python:${DHI_PYTHON_VERSION}-debian${DHI_DEBIAN_VERSION} AS dhi

# https://github.com/opencontainers/image-spec/blob/main/annotations.md
LABEL org.opencontainers.image.title="app-name"
LABEL org.opencontainers.image.description="app-description"
LABEL org.opencontainers.image.authors="Support - support@company.com"
LABEL org.opencontainers.image.vendor="Company Inc."

# Not persisted into the runtime image
ARG USER=nonroot
ARG ID=65532
ARG HOME=/app
ARG VIRTUAL_ENV="${HOME}/.venv"
ARG MODE=505

# Place executables in the environment at the front of the path
ENV PATH="${VIRTUAL_ENV}/bin:${PATH}"

# Set working directory
WORKDIR ${HOME}

# Copy Python installation and application virtual env from the builder, as well as the healthcheck
COPY --from=builder-dhi --chmod=${MODE} ${HOME}/.venv ${HOME}/.venv
COPY --chmod=${MODE} docker/healthcheck.py ${HOME}/healthcheck.py

USER ${USER}

HEALTHCHECK --interval=60s --timeout=10s --start-interval=10s --start-period=10s --retries=3 \
    CMD ["python healthcheck.py || exit 1"]

ENTRYPOINT ["app-name"]
EXPOSE 5678
