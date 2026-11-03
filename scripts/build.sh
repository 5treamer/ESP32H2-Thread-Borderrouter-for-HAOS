#!/usr/bin/env bash
# Builds the RCP firmware and a single merged image (flash at 0x0).
# Runs inside the espressif/idf:<version> container; no local ESP-IDF required.
#
# Output in ./out/:
#   merged-binary.bin          flash image, address 0x0
#   merged-binary.bin.sha256   SHA256 checksum (sha256sum format)
#   build.log                  full build log
#   sdkconfig                  resulting configuration
#   versions.txt               IDF / OpenThread / Spinel versions
#   flasher_args.json          individual images and offsets
set -uo pipefail

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OUT="${PROJECT_DIR}/out"
mkdir -p "${OUT}"
LOG="${OUT}/build.log"
: > "${LOG}"

log() { echo "### $*" | tee -a "${LOG}"; }

# Load the ESP-IDF environment (GitHub Actions skips the image entrypoint).
if ! command -v idf.py >/dev/null 2>&1; then
  # shellcheck disable=SC1091
  . "${IDF_PATH:?IDF_PATH not set}/export.sh" >>"${LOG}" 2>&1
fi

cd "${PROJECT_DIR}"

collect_info() {
  {
    echo "build_date_utc: $(date -u +%Y-%m-%dT%H:%M:%SZ)"
    echo "git_commit: $(git -C "${PROJECT_DIR}" rev-parse --verify -q HEAD || echo unknown)"
    echo "git_describe: $(git -C "${PROJECT_DIR}" describe --tags --always --dirty 2>/dev/null || echo unknown)"
    echo "idf_version: $(idf.py --version 2>/dev/null || echo unknown)"
    echo "idf_git_commit: $(git -C "${IDF_PATH}" rev-parse HEAD 2>/dev/null || echo unknown)"
    OT="${IDF_PATH}/components/openthread/openthread"
    echo "openthread_commit: $(git -C "${OT}" rev-parse HEAD 2>/dev/null || echo unknown)"
    echo "openthread_commit_date: $(git -C "${OT}" log -1 --format=%cI 2>/dev/null || echo unknown)"
    SPINEL_H="${OT}/src/lib/spinel/spinel.h"
    if [ -f "${SPINEL_H}" ]; then
      grep -E '#define SPINEL_(PROTOCOL_VERSION_THREAD_MAJOR|PROTOCOL_VERSION_THREAD_MINOR|RCP_API_VERSION|MIN_HOST_SUPPORTED_RCP_API_VERSION)\b' "${SPINEL_H}" \
        | awk '{print "spinel_" tolower(substr($2,8)) ": " $3}'
    fi
    echo "esptool: $(python -m esptool version 2>/dev/null | tail -1 || echo unknown)"
    echo "toolchain: $(riscv32-esp-elf-gcc --version 2>/dev/null | head -1 || echo unknown)"
  } > "${OUT}/versions.txt"
}

finish() {
  rc=$?
  collect_info || true
  [ -f sdkconfig ] && cp sdkconfig "${OUT}/sdkconfig"
  [ -f build/flasher_args.json ] && cp build/flasher_args.json "${OUT}/"
  [ -f dependencies.lock ] && cp dependencies.lock "${OUT}/"
  log "exit code: ${rc}"
  exit "${rc}"
}
trap finish EXIT

set -e
log "set-target esp32h2"
# set-target deletes an existing sdkconfig and regenerates it from sdkconfig.defaults.
idf.py set-target esp32h2 2>&1 | tee -a "${LOG}"

log "configuration check"
# Kconfig silently drops options whose dependencies are not met; fail in that case.
for opt in \
  'CONFIG_IDF_TARGET="esp32h2"' \
  'CONFIG_OPENTHREAD_RADIO=y' \
  'CONFIG_OPENTHREAD_RCP_USB_SERIAL_JTAG=y' \
  'CONFIG_ESP_CONSOLE_UART_DEFAULT=y' \
  'CONFIG_LOG_DEFAULT_LEVEL_NONE=y' \
  'CONFIG_BOOTLOADER_LOG_LEVEL_NONE=y' \
  'CONFIG_OPENTHREAD_LOG_LEVEL_NONE=y' \
  'CONFIG_ESPTOOLPY_FLASHSIZE="4MB"'; do
  if grep -qxF "${opt}" sdkconfig; then
    echo "OK         ${opt}" | tee -a "${LOG}"
  else
    echo "MISSING    ${opt}" | tee -a "${LOG}"
    exit 2
  fi
done
for opt in CONFIG_ESP_CONSOLE_USB_SERIAL_JTAG CONFIG_OPENTHREAD_CONSOLE_ENABLE CONFIG_OPENTHREAD_CLI; do
  if grep -qx "${opt}=y" sdkconfig; then
    echo "FORBIDDEN  ${opt}=y" | tee -a "${LOG}"
    exit 2
  fi
  echo "OK         ${opt} not set" | tee -a "${LOG}"
done

log "build"
idf.py build 2>&1 | tee -a "${LOG}"

log "dependencies.lock unchanged"
# The committed dependencies.lock pins registry components including their hashes.
if git -C "${PROJECT_DIR}" ls-files --error-unmatch dependencies.lock >/dev/null 2>&1; then
  if ! git -C "${PROJECT_DIR}" diff --exit-code -- dependencies.lock | tee -a "${LOG}"; then
    echo "ERROR: dependencies.lock was modified by the build" | tee -a "${LOG}"
    exit 3
  fi
  echo "OK         dependencies.lock unchanged" | tee -a "${LOG}"
fi

log "merge-bin"
idf.py merge-bin -o merged-binary.bin 2>&1 | tee -a "${LOG}"
MERGED="$(find build -maxdepth 1 -name merged-binary.bin | head -1)"
[ -n "${MERGED}" ] || MERGED="merged-binary.bin"
cp "${MERGED}" "${OUT}/merged-binary.bin"

log "checksum"
( cd "${OUT}" && sha256sum merged-binary.bin | tee merged-binary.bin.sha256 ) | tee -a "${LOG}"

log "image info"
python -m esptool --chip esp32h2 image_info "${OUT}/merged-binary.bin" 2>&1 | tee -a "${LOG}" || true
ls -l "${OUT}" | tee -a "${LOG}"
