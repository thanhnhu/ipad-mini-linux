FROM node:22-bookworm AS node
FROM eclipse-temurin:25-jdk-jammy
COPY --from=node /usr/local /usr/local
RUN apt-get update && apt-get install -y --no-install-recommends unzip curl ca-certificates python3 build-essential bison flex && rm -rf /var/lib/apt/lists/*
RUN curl -fL -o /tmp/g.zip https://github.com/NationalSecurityAgency/ghidra/releases/download/Ghidra_12.2_build/ghidra_12.2_PUBLIC_20261016.zip \
 && unzip -q /tmp/g.zip -d /opt && rm /tmp/g.zip
RUN cd /opt/ghidra_12.2_PUBLIC/Ghidra/Features/Decompiler/src/decompile/cpp && make ARCH_TYPE= -j4 ghidra_opt 2>&1 | tail -3 \
 && mkdir -p /opt/ghidra_12.2_PUBLIC/Ghidra/Features/Decompiler/os/linux_arm_64 \
 && cp ghidra_opt /opt/ghidra_12.2_PUBLIC/Ghidra/Features/Decompiler/os/linux_arm_64/decompile
RUN npm install -g rea-agents@6.9.0 2>&1 | tail -3
ENV GHIDRA_INSTALL_DIR=/opt/ghidra_12.2_PUBLIC
WORKDIR /work
