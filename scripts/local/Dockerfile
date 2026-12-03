FROM debian:trixie-slim

RUN apt-get update \
    && apt-get install -y --no-install-recommends gnat gprbuild python3-watchdog util-linux \
    && rm -rf /var/lib/apt/lists/*

COPY --chmod=755 ada-dev /usr/local/bin/ada-dev
