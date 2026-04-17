FROM ubuntu:22.04

LABEL maintainer="Catnip Games DevOps Team"
LABEL description="Managed Node (game server / matchmaking / auth / dev)"

ENV DEBIAN_FRONTEND=noninteractive

RUN apt-get update && apt-get install -y \
    openssh-server \
    python3 python3-pip \
    curl wget \
    net-tools iputils-ping \
    sudo \
    && apt-get clean && rm -rf /var/lib/apt/lists/*

#  SSH configuration 
RUN mkdir -p /var/run/sshd /root/.ssh && chmod 700 /root/.ssh

RUN echo "root:catnip2024" | chpasswd

# Allow root login with both password AND pubkey
RUN sed -i 's/#PermitRootLogin prohibit-password/PermitRootLogin yes/' /etc/ssh/sshd_config && \
    sed -i 's/PermitRootLogin prohibit-password/PermitRootLogin yes/' /etc/ssh/sshd_config && \
    sed -i 's/#PasswordAuthentication yes/PasswordAuthentication yes/' /etc/ssh/sshd_config && \
    sed -i 's/PasswordAuthentication no/PasswordAuthentication yes/' /etc/ssh/sshd_config && \
    sed -i 's/#PubkeyAuthentication yes/PubkeyAuthentication yes/' /etc/ssh/sshd_config && \
    sed -i 's/UsePAM yes/UsePAM no/' /etc/ssh/sshd_config && \
    echo "PermitRootLogin yes" >> /etc/ssh/sshd_config && \
    echo "PasswordAuthentication yes" >> /etc/ssh/sshd_config

#  node_exporter 
# Download at build time so it is always available
ARG NE_VER=1.7.0
RUN curl -fsSL \
      "https://github.com/prometheus/node_exporter/releases/download/v${NE_VER}/node_exporter-${NE_VER}.linux-amd64.tar.gz" \
      -o /tmp/ne.tar.gz 2>/dev/null \
    && tar -xzf /tmp/ne.tar.gz -C /tmp \
    && mv /tmp/node_exporter-${NE_VER}.linux-amd64/node_exporter /usr/local/bin/ \
    && chmod +x /usr/local/bin/node_exporter \
    && rm -rf /tmp/ne* \
    || echo "WARNING: node_exporter download failed (no internet) — install manually"

# Create textfile collector directory
RUN mkdir -p /var/lib/node_exporter/textfile_collector

COPY entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh

EXPOSE 22 9100

ENTRYPOINT ["/entrypoint.sh"]
