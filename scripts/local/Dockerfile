FROM ubuntu:resolute

ARG ALIRE_VERSION=2.1.1
ARG ALIRE_SHA256=09c66bcd8c35dd4b97b72c3d9b76e44caa6964a2db35aba069f396f00f1f64c7

RUN apt-get update \
    && apt-get install -y --no-install-recommends \
       ca-certificates curl git gnat-12 gprbuild gcc g++ make unzip \
       libssl-dev libpq-dev postgresql-client liblzma-dev zlib1g-dev python3-watchdog util-linux \
    && rm -rf /var/lib/apt/lists/*

RUN curl --fail --location --silent --show-error \
       "https://github.com/alire-project/alire/releases/download/v${ALIRE_VERSION}/alr-${ALIRE_VERSION}-bin-x86_64-linux.zip" \
       --output /tmp/alr.zip \
    && echo "${ALIRE_SHA256}  /tmp/alr.zip" | sha256sum --check --status \
    && mkdir -p /opt/alire \
    && unzip -q /tmp/alr.zip -d /opt/alire \
    && chmod 755 /opt/alire/bin/alr \
    && ln -s /opt/alire/bin/alr /usr/local/bin/alr \
    && rm /tmp/alr.zip

ENV PATH="/opt/alire/bin:${PATH}"

COPY --chmod=755 scripts/local/ada-dev /usr/local/bin/ada-dev
COPY --chmod=755 scripts/local/bootstrap-db /usr/local/bin/bootstrap-db
COPY alire/alire.lock /opt/ada-project/alire.lock
