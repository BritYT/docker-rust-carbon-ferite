FROM debian:bookworm-slim

LABEL org.opencontainers.image.source="https://github.com/BritYT/docker-rust-carbon-ferite"

RUN dpkg --add-architecture i386 \
    && apt-get update \
    && apt-get install -y --no-install-recommends \
        ca-certificates \
        curl \
        iproute2 \
        jq \
        lib32gcc-s1 \
        lib32stdc++6 \
        libgdiplus \
        libsdl2-2.0-0:i386 \
        moreutils \
        tzdata \
        unzip \
    && rm -rf /var/lib/apt/lists/* \
    && useradd --create-home --home-dir /home/container --shell /bin/bash container

COPY entrypoint.sh /entrypoint.sh
COPY start_server.sh /start_server.sh
COPY LinuxStdinSupport.dll /LinuxStdinSupport.dll

ENV USER=container \
    HOME=/home/container

WORKDIR /home/container
USER container

CMD ["/bin/bash", "/entrypoint.sh"]
