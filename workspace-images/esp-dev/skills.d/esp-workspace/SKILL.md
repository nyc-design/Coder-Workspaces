---
name: esp-workspace
description: Build, emulate, test and flash ESP32, ESP32-S3 and ESP32-S31 firmware in the esp-dev workspace, with the preinstalled ESP-IDF, QEMU, esp-emu, pytest-embedded and Wokwi, and flash a board plugged into the user's computer. Use for any ESP-IDF work in this workspace, together with the esp-idf skill.
---

# ESP firmware in the esp-dev workspace

The `esp-idf` skill covers ESP-IDF itself. This skill covers what is specific to this workspace: where ESP-IDF is, which emulator to use for which chip, and how firmware reaches a real board.

## Environment

- ESP-IDF v6.1.1 is installed at `/opt/esp/idf` and is already on `PATH` in every shell. Do not source `export.sh` and do not install EIM. The `esp-idf` skill's EIM steps do not apply here.
- `python3` and `pip` on `PATH` belong to ESP-IDF's Python environment. Use `uv` for a project's own Python environment.
- If a project pins a different ESP-IDF version, tell the user instead of installing one.
- `esp-smoke-check [target ...]` builds `hello_world` and boots it in the emulators. Run it when the toolchain itself seems broken.

## Chips

| Chip | ESP-IDF status | QEMU | esp-emu |
|---|---|---|---|
| ESP32 | supported | yes | yes |
| ESP32-S3 | supported | yes | yes |
| ESP32-S31 | preview target | no | yes |

The S31 is a preview target in ESP-IDF 6.1, so `set-target` needs `--preview`, for example `idf.py --preview set-target esp32s31`.

## Emulating firmware

Pick the emulator by what the test needs.

- **QEMU** (ESP32, ESP32-S3) emulates the CPU, flash, PSRAM, UART, GPIO strapping, crypto and eFuses. It does not emulate Wi-Fi or Bluetooth. `idf.py qemu` builds the flash image and prints the UART on stdout. It runs until stopped, so wrap it, for example `timeout 30 idf.py qemu < /dev/null > qemu.log`. The user can run `idf.py qemu monitor` in a terminal for an interactive console with decoded backtraces.
- **esp-emu** (ESP32, ESP32-S3, ESP32-S31) is Espressif's beta emulator. It also emulates Wi-Fi station mode and BLE. Run `idf.py merge-bin`, then `esp-emu --chip esp32s3 --firmware build/merged-binary.bin --timeout 30s --exit-on "some log line"`. `--exit-on` stops the emulator as soon as the UART prints the text. esp-emu also exits with 0 when `--timeout` runs out, so a test must check the output, for example by piping it through `grep -q "some log line"`. `esp-emu --help` lists the networking, Wi-Fi, GDB and peripheral options.
- **pytest-embedded** runs the same Python test against an emulator or a real board. `pytest --target esp32 --embedded-services idf,qemu` uses QEMU; `--embedded-services esp,idf --port <port>` uses a board.
- **Wokwi** simulates whole circuits with external parts such as sensors and displays, in Wokwi's cloud. The user is on the free plan with 50 simulation minutes per 30 days, so prefer QEMU or esp-emu, and ask before running Wokwi. It needs a `wokwi.toml` and a `diagram.json` in the project (`wokwi-cli init` creates them). The token comes from `just -g refresh-secrets` into `~/.secrets/WOKWI_CLI_TOKEN`; agent shells don't read `~/.bashrc`, so pass it explicitly: `WOKWI_CLI_TOKEN="$(cat ~/.secrets/WOKWI_CLI_TOKEN)" wokwi-cli --timeout 10000 --expect-text "Hello"`.

## Flashing a real board

The board is plugged into the user's Mac or Windows PC, and this workspace has no USB access to it. Never flash unless the user asks or agrees, and confirm the target chip first.

**In the browser (default).** The user opens this workspace's code-server in Chrome or Edge (Safari has no Web Serial). After `idf.py build`, they run **ESP-IDF-Web: Flash** or **ESP-IDF-Web: Flash and Monitor** from the command palette or the status bar, and pick the board's serial port. In the browser, the ESP-IDF extension's own Flash, Monitor and Build-Flash-Monitor buttons call these same ESP-IDF-Web commands. The command reads `build/flasher_args.json` in the workspace folder, which `idf.py build` writes. The browser flasher's ESP32-S31 support is new, so if an S31 fails to flash this way, use the fallback.

**From the command line (fallback).** The user shares the serial port over RFC2217 and tunnels it into the workspace:

1. On their computer, install esptool once (`brew install esptool` or `pipx install esptool` on a Mac; on Windows, unzip `esp_rfc2217_server.exe` from the esptool release assets).
2. Run `esp_rfc2217_server -v -p 4000 <port>`, where the port is for example `/dev/cu.usbserial-0001` or `COM3`.
3. In a second terminal, run `coder ssh -R 4000:localhost:4000 <workspace-name>` and leave it open.

`ESPPORT` is already set to `rfc2217://localhost:4000?ign_set_control`, so `idf.py flash monitor` then works without `-p`. Remote ports do not support the chip's native USB port (USB-Serial-JTAG or USB-OTG), because esptool can't see its USB IDs over the network. On a board with two USB ports, use the one wired to the USB-to-UART chip. On a native-USB-only board, ask the user to hold BOOT, tap RESET and release BOOT, then flash from `build/` with `python -m esptool --chip <target> -p "$ESPPORT" --before no-reset write-flash @flash_args`.
