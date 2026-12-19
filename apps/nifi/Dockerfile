# syntax=docker/dockerfile:1
ARG NIFI_BASE_IMAGE=apache/nifi:2.13.0@sha256:bc4f695c6ae29c51b68062a16463fb4f6c93ccac8609e774d5097af0be034672

FROM ${NIFI_BASE_IMAGE}

SHELL ["/bin/bash", "-o", "pipefail", "-c"]

# Match the downloaded NARs to the Apache NiFi version in NIFI_BASE_IMAGE.
ARG NIFI_VERSION=2.13.0
ARG GROOVY_VERSION=5.1.0

ARG HTTP_PROXY=""
ARG HTTPS_PROXY=""
ARG no_proxy=""
ARG DEBIAN_FRONTEND=noninteractive

ARG TZ="Europe/London"

ENV TZ=${TZ}
# Make the bundled Python dependencies and CogStack modules available to processors.
ENV PYTHONPATH=${NIFI_HOME}/python/framework

# python stuff
ENV PIP_PREFER_BINARY=1
ENV PIP_DISABLE_PIP_VERSION_CHECK=1
ENV PIP_NO_CACHE_DIR=1
# Turns off buffering for easier container logging
ENV PYTHONUNBUFFERED=1


USER root

# Install system dependencies using the repositories provided by the base image.
RUN set -eux; \
    apt-get update; \
    apt-get install -y --no-install-recommends \
      apt-utils \
      build-essential \
      ca-certificates \
      cmake \
      curl \
      git \
      iputils-ping \
      jq \
      libpq-dev \
      libsqlite3-dev \
      libssl-dev \
      make \
      openssl \
      python3.11 \
      python3.11-dev \
      python3-dev \
      python3-pip \
      python3-venv \
      software-properties-common \
      sqlite3 \
      ssl-cert \
      tzdata \
      unzip \
      zip; \
    apt-get clean; \
    rm -rf /var/lib/apt/lists/*

# Install uv as root.
ENV HOME=/root
ENV UV_INSTALL_DIR=/usr/local/bin

# Install the exact or minimum uv version required by the repository.
COPY pyproject.toml /tmp/cogstack_nifi/pyproject.toml
RUN set -eux; \
    UV_VERSION="$(sed -nE 's/^required-version = "(==|>=)([0-9]+\.[0-9]+\.[0-9]+)"$/\2/p' /tmp/cogstack_nifi/pyproject.toml)"; \
    test -n "${UV_VERSION}" || { echo 'Expected tool.uv.required-version to be ==X.Y.Z or >=X.Y.Z in pyproject.toml' >&2; exit 1; }; \
    curl -LsSf "https://astral.sh/uv/${UV_VERSION}/install.sh" -o /tmp/install_uv.sh; \
    bash /tmp/install_uv.sh; \
    rm /tmp/install_uv.sh

######################################## Python / PIP SECTION ########################################

RUN uv pip install --no-cache-dir --break-system-packages --system --upgrade pip setuptools wheel

# Install locked runtime dependencies before copying CogStack sources so code
# changes can reuse the dependency layer.
# Keep Rust available for source builds and remove it in the same layer.
COPY uv.lock /tmp/cogstack_nifi/uv.lock
RUN set -eux; \
    rust_toolchain="$(mktemp -d)"; \
    export CARGO_HOME="$rust_toolchain/cargo" RUSTUP_HOME="$rust_toolchain/rustup"; \
    export PATH="$CARGO_HOME/bin:$PATH"; \
    curl -fsSL https://sh.rustup.rs -o "$rust_toolchain/install.sh"; \
    sh "$rust_toolchain/install.sh" -y --profile minimal --no-modify-path; \
    uv export \
      --project /tmp/cogstack_nifi \
      --frozen \
      --no-dev \
      --no-emit-project \
      --format requirements.txt \
      --output-file /tmp/cogstack_nifi/requirements.txt \
    && uv pip install \
      --no-cache-dir \
      --break-system-packages \
      --target=${NIFI_HOME}/python/framework \
      -r /tmp/cogstack_nifi/requirements.txt \
      --index-url https://pypi.org/simple \
    && rm -rf "$rust_toolchain"

#######################################################################################################

# solve groovy grape proxy issues, grape ignores the current environment's proxy settings
ENV JAVA_OPTS="-Dhttp.proxyHost=${HTTP_PROXY} -Dhttps.proxyHost=${HTTPS_PROXY} -Dhttp.nonProxyHosts=${no_proxy}"


# Install Groovy
WORKDIR /opt/nifi/groovy

RUN set -eux; \
  url1="https://repo.maven.apache.org/maven2/org/apache/groovy/groovy-binary/${GROOVY_VERSION}/groovy-binary-${GROOVY_VERSION}.zip"; \
  url2="https://archive.apache.org/dist/groovy/${GROOVY_VERSION}/distribution/apache-groovy-binary-${GROOVY_VERSION}.zip"; \
  curl -fsSL --retry 8 --retry-delay 3 --connect-timeout 20 -o groovy.zip "$url1" \
    || curl -fsSL --retry 8 --retry-delay 3 --connect-timeout 20 -o groovy.zip "$url2"; \
  unzip groovy.zip; rm groovy.zip

ENV GROOVY_BIN=/opt/nifi/groovy/groovy-${GROOVY_VERSION}/bin
RUN $GROOVY_BIN/grape -V install org.apache.avro avro 1.12.0

####################################### NAR INSTALL SECTION ##########################################
# INSTALL NAR extensions 
WORKDIR /opt/nifi/nifi-current/lib/

# Add the extra extensions. Use the last working repository if CI hits a rate limit.
RUN set -eu; \
  repository="https://repo.maven.apache.org/maven2"; \
  fallback="https://maven-central.storage-download.googleapis.com/maven2"; \
  curl_options=( -fsSL --connect-timeout 20 --retry 2 --retry-connrefused --retry-max-time 120 ); \
  nars=( \
    nifi-snowflake-processors-nar \
    nifi-snowflake-services-nar \
    nifi-snowflake-services-api-nar \
    nifi-sql-reporting-nar \
    nifi-parquet-nar \
    nifi-iotdb-nar \
    nifi-hadoop-libraries-nar \
    nifi-hadoop-nar \
    nifi-graph-nar \
    nifi-other-graph-services-nar \
    nifi-graph-client-service-api-nar \
    nifi-couchbase-nar \
    nifi-media-nar \
    nifi-neo4j-cypher-service-nar \
    nifi-nar-provider-service-api-nar \
  ); \
  for artifact in "${nars[@]}"; do \
    nar="${artifact}-${NIFI_VERSION}.nar"; \
    path="org/apache/nifi/${artifact}/${NIFI_VERSION}/${nar}"; \
    echo "Downloading ${nar} from ${repository}"; \
    if ! curl "${curl_options[@]}" -o "${nar}.tmp" "${repository}/${path}"; then \
      echo "Retrying ${nar} from ${fallback}" >&2; \
      curl "${curl_options[@]}" -o "${nar}.tmp" "${fallback}/${path}"; \
      previous_repository="${repository}"; \
      repository="${fallback}"; \
      fallback="${previous_repository}"; \
    fi; \
    mv "${nar}.tmp" "${nar}"; \
  done

########################################################################################################

ARG NIFI_UID=1000
ARG NIFI_GID=1000

RUN [ "$NIFI_UID" -gt 0 ] && [ "$NIFI_GID" -gt 0 ] || \
    { echo "NIFI_UID and NIFI_GID must be positive integers" >&2; exit 1; }

# Establish the nifi Python package on the framework's import path.
COPY --chown=${NIFI_UID}:${NIFI_GID} __init__.py ${NIFI_HOME}/python/framework/nifi/__init__.py

# Use the resource paths referenced by flows. NiFi discovers native Python
# processors in its python_extensions directory.
COPY --chown=${NIFI_UID}:${NIFI_GID} drivers /opt/nifi/drivers
COPY --chown=${NIFI_UID}:${NIFI_GID} user_schemas /opt/nifi/user_schemas
COPY --chown=${NIFI_UID}:${NIFI_GID} user_templates /opt/nifi/user_templates
COPY --chown=${NIFI_UID}:${NIFI_GID} user_scripts /opt/nifi/user_scripts
COPY --chown=${NIFI_UID}:${NIFI_GID} user_python_extensions /opt/nifi/nifi-current/python_extensions
COPY --chmod=755 docker/healthcheck.sh /opt/nifi/scripts/cogstack-healthcheck.sh

# Tune Apache's default configuration to reload TLS stores and give active
# processors time to stop. Supply deployment credentials and configuration at runtime.
RUN sed -i \
      -e 's|^nifi.security.autoreload.enabled=.*|nifi.security.autoreload.enabled=true|' \
      -e 's|^nifi.flowcontroller.graceful.shutdown.period=.*|nifi.flowcontroller.graceful.shutdown.period=30 sec|' \
      "${NIFI_HOME}/conf/nifi.properties" \
    && sed -i 's|^graceful.shutdown.seconds=.*|graceful.shutdown.seconds=60|' "${NIFI_HOME}/conf/bootstrap.conf" 


# We keep a copy of the image conf folder because we use it later in Helm to copy contents directly to the PVC 
# rather than doing the weird trick where we create a init container to copy contents, no more initContainer needed :)
RUN cp -a "${NIFI_HOME}/conf" /tmp/cogstack_nifi/conf && chown -R "${NIFI_UID}:${NIFI_GID}" /tmp/cogstack_nifi/conf

# Remap Apache's NiFi account for custom UID/GID builds. The owner-only
# executables must follow the account when its UID changes.
# Point nifi.user_scripts at /opt/nifi/user_scripts so imports use the same
# files as the Compose development bind mount.
RUN set -eux; \
    if [ "$(id -g nifi)" != "${NIFI_GID}" ]; then groupmod -o -g "${NIFI_GID}" nifi; fi; \
    if [ "$(id -u nifi)" != "${NIFI_UID}" ]; then \
      usermod -o -u "${NIFI_UID}" nifi; \
      chown -R "${NIFI_UID}:${NIFI_GID}" "${NIFI_HOME}" "${NIFI_TOOLKIT_HOME}"; \
    fi; \
    mkdir -p "${NIFI_HOME}/run" "${NIFI_HOME}/work/python" \
      "${NIFI_HOME}/logs/user_scripts" "${NIFI_HOME}/state/user_scripts/db" \
      /opt/nifi/pipeline/flowfile-errors /data /opt/models; \
    ln -sT /opt/nifi/user_scripts "${NIFI_HOME}/python/framework/nifi/user_scripts"; \
    chown -R "${NIFI_UID}:${NIFI_GID}" \
      "${NIFI_HOME}"/{conf,logs,run,work,database_repository,flowfile_repository,content_repository,provenance_repository,state,nar_extensions,python_extensions} \
      /home/nifi /opt/nifi/pipeline/flowfile-errors /data /opt/models

COPY --chmod=755 docker/entrypoint.sh /opt/nifi/scripts/cogstack-entrypoint.sh


ENV COGSTACK_NIFI_MODE=docker
ENV HOME=/home/nifi
ENV NIFI_WEB_HTTPS_HOST="0.0.0.0"
ENV PATH=/usr/local/bin:${JAVA_HOME}/bin:/usr/local/sbin:/usr/sbin:/usr/bin:/sbin:/bin
ENV UV_CACHE_DIR=/opt/nifi/nifi-current/work/python/uv-cache
ENV PYTHONPYCACHEPREFIX=/opt/nifi/nifi-current/work/python/pycache
ENV NIFI_USER_SCRIPT_LOGS_DIR=/opt/nifi/nifi-current/logs/user_scripts
ENV NIFI_USER_SCRIPT_DB_DIR=/opt/nifi/nifi-current/state/user_scripts/db

WORKDIR /opt/nifi/nifi-current
USER ${NIFI_UID}:${NIFI_GID}

HEALTHCHECK --interval=30s --timeout=10s --start-period=300s --retries=3 \
  CMD ["/opt/nifi/scripts/cogstack-healthcheck.sh", "ready"]

ENTRYPOINT ["/opt/nifi/scripts/cogstack-entrypoint.sh"]
