FROM ubuntu:22.04

LABEL maintainer="Catnip Games DevOps Team"
LABEL description="Ansible Control Node for PatchOps"

ENV DEBIAN_FRONTEND=noninteractive

RUN apt-get update && apt-get install -y \
    python3 python3-pip \
    ansible \
    openssh-client \
    sshpass \
    curl wget vim git \
    net-tools iputils-ping \
    jq \
    && pip3 install netaddr jmespath \
    && apt-get clean && rm -rf /var/lib/apt/lists/*

# Pre-create .ssh with correct perms
RUN mkdir -p /root/.ssh && chmod 700 /root/.ssh

# Bake ansible.cfg into /etc/ansible so it is NOT picked up from
# the world-writable /opt/ansible mount (removes the warning)
RUN mkdir -p /etc/ansible
COPY ansible.cfg /etc/ansible/ansible.cfg

WORKDIR /opt/ansible

COPY entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh

ENTRYPOINT ["/entrypoint.sh"]
CMD ["tail", "-f", "/dev/null"]
