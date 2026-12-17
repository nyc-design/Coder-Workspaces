# ESP32 firmware image: ESP-IDF with every chip toolchain, Espressif's QEMU,
# esp-emu and wokwi-cli, on top of cpp-dev (CMake, Ninja, GDB, clangd, ccache).

# ESP-IDF comes from Espressif's official image, which uses the same Ubuntu 24.04
# and Python 3.12 as base-dev and installs everything under /opt/esp. When you bump
# the tag, also update the versioned paths in the ENV block below; esp-smoke-check
# compares them with `idf_tools.py export` and fails the build when they differ.
ARG ESP_IDF_TAG=v6.1.1
FROM espressif/idf:${ESP_IDF_TAG} AS esp-idf

# The git history is 2.2 GB of the 2.8 GB ESP-IDF folder. ESP-IDF release archives
# ship a version.txt instead of .git, and ESP-IDF's CMake reads that file.
RUN cd /opt/esp/idf \
 && git describe --tags --exact-match > version.txt \
 && find . -name .git -prune -exec rm -rf {} +

FROM ghcr.io/nyc-design/workspace-images/cpp-dev:latest

USER root

# ESP-IDF's runtime packages, taken from the apt list in ESP-IDF's own
# tools/docker/Dockerfile. QEMU needs libglib2.0, libpixman, libsdl2 and libslirp.
RUN export DEBIAN_FRONTEND=noninteractive \
 && apt-get update -y \
 && apt-get install -y --no-install-recommends \
        bison bzip2 ca-certificates ccache check curl flex git git-lfs gperf lcov \
        libbsd-dev libffi-dev libglib2.0-0 libncurses-dev libpixman-1-0 \
        libsdl2-2.0-0 libslirp0 libusb-1.0-0-dev make ninja-build python3 \
        python3-venv ruby unzip wget xz-utils zip \
 && rm -rf /var/lib/apt/lists/*

COPY --from=esp-idf --chown=coder:coder /opt/esp /opt/esp

# What `. $IDF_PATH/export.sh` would set, as plain ENV so that agent shells
# (non-interactive `sh -c`) and the ESP-IDF extension see ESP-IDF without sourcing
# anything. The extension reads IDF_PATH, IDF_TOOLS_PATH and IDF_PYTHON_ENV_PATH
# from the environment. The Python environment comes first on PATH, as in export.sh,
# so python3 and pip are ESP-IDF's. ESPPORT is the RFC2217 fallback for flashing a
# board on the user's computer through `coder ssh -R 4000:localhost:4000`.
ENV IDF_PATH=/opt/esp/idf \
    IDF_TOOLS_PATH=/opt/esp \
    IDF_PYTHON_ENV_PATH=/opt/esp/python_env/idf6.1_py3.12_env \
    IDF_PYTHON_CHECK_CONSTRAINTS=no \
    IDF_CCACHE_ENABLE=1 \
    ESP_IDF_VERSION=6.1 \
    ESP_ROM_ELF_DIR=/opt/esp/tools/esp-rom-elfs/20260528/ \
    OPENOCD_SCRIPTS=/opt/esp/tools/openocd-esp32/v0.12.0-esp32-20260831/openocd-esp32/share/openocd/scripts \
    ESPPORT=rfc2217://localhost:4000?ign_set_control \
    PATH=/opt/esp/tools/xtensa-esp-elf-gdb/17.1_20260402/xtensa-esp-elf-gdb/bin:/opt/esp/tools/riscv32-esp-elf-gdb/17.1_20260402/riscv32-esp-elf-gdb/bin:/opt/esp/tools/xtensa-esp-elf/esp-15.2.0_20251204/xtensa-esp-elf/bin:/opt/esp/tools/riscv32-esp-elf/esp-15.2.0_20251204/riscv32-esp-elf/bin:/opt/esp/tools/esp32ulp-elf/2.38_20240113/esp32ulp-elf/bin:/opt/esp/tools/cmake/4.0.3/bin:/opt/esp/tools/openocd-esp32/v0.12.0-esp32-20260831/openocd-esp32/bin:/opt/esp/tools/qemu-xtensa/esp_develop_9.2.2_20260417/qemu/bin:/opt/esp/tools/qemu-riscv32/esp_develop_9.2.2_20260417/qemu/bin:/opt/esp/tools/esp-clangd/esp-21.1.3_20260408/esp-clangd/bin:/opt/esp/python_env/idf6.1_py3.12_env/bin:/opt/esp/idf/tools:$PATH

# esp-emu: Espressif's emulator, which also emulates Wi-Fi and BLE (QEMU does not).
# wokwi-cli: Wokwi's cloud simulator for circuits with external parts; it needs
# WOKWI_CLI_TOKEN. Both are single static binaries, pinned with SHA-256 per arch.
ARG ESP_EMU_VERSION=1.6.0
ARG WOKWI_CLI_VERSION=0.29.1
RUN set -eu; \
    case "$(uname -m)" in \
      x86_64) emu_target=x86_64-unknown-linux-gnu; emu_sha=702c6b3e10eeca2634c4a760cb7f03997a47cbf30c58fc155c95f7b610402dec; \
              wokwi_arch=x64; wokwi_sha=3c9d6da007d008a3822ab468318037285440055132c59fd659d7306e40f14258 ;; \
      aarch64) emu_target=aarch64-unknown-linux-gnu; emu_sha=c13ae18cf8733aa95242a3c232b281b597ab5bc36b80d0fdf0bdf66149217f3f; \
              wokwi_arch=arm64; wokwi_sha=ef442aad00f5cc2878dd239e77b1b3ca72c3f3292390b151b0d8818733b3eeee ;; \
      *) echo "unsupported architecture $(uname -m)" >&2; exit 1 ;; \
    esac; \
    emu_name="esp-emu-${ESP_EMU_VERSION}-${emu_target}"; \
    curl -fsSL -o /tmp/esp-emu.tar.gz "https://github.com/espressif/esp-emulator/releases/download/v${ESP_EMU_VERSION}/${emu_name}.tar.gz"; \
    echo "${emu_sha}  /tmp/esp-emu.tar.gz" | sha256sum -c -; \
    tar -xzf /tmp/esp-emu.tar.gz -C /tmp; \
    install -m 0755 "/tmp/${emu_name}/esp-emu" /usr/local/bin/esp-emu; \
    curl -fsSL -o /usr/local/bin/wokwi-cli "https://github.com/wokwi/wokwi-cli/releases/download/v${WOKWI_CLI_VERSION}/wokwi-cli-linuxstatic-${wokwi_arch}"; \
    echo "${wokwi_sha}  /usr/local/bin/wokwi-cli" | sha256sum -c -; \
    chmod 0755 /usr/local/bin/wokwi-cli; \
    rm -rf /tmp/esp-emu.tar.gz "/tmp/${emu_name}"

COPY --chmod=0755 workspace-images/esp-dev/scripts/esp-smoke-check /usr/local/bin/esp-smoke-check

USER coder

# ESP-IDF's "ci" Python feature adds pytest-embedded, which runs one test against
# QEMU or a real board. Installed as coder because /opt/esp belongs to coder.
RUN python3 "$IDF_PATH/tools/idf_tools.py" --non-interactive install-python-env --features core,ci \
 && rm -rf /home/coder/.cache/pip

# Build-time gate: checks the ENV above against ESP-IDF, then builds hello_world
# for ESP32, ESP32-S3 and ESP32-S31 and boots it in QEMU and esp-emu. It stays
# installed for on-demand re-runs and deletes its own scratch folder.
RUN esp-smoke-check

# Layered workspace contributions, last so that editing them skips the smoke check.
# One RUN keeps them in one layer.
USER root
RUN --mount=type=bind,source=workspace-images,target=/tmp/workspace-images \
    sh /tmp/workspace-images/base-dev/scripts/install-workspace-layer /tmp/workspace-images/esp-dev 20-esp
USER coder
