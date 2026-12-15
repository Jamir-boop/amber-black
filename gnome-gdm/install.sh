#!/usr/bin/env bash

set -Eeuo pipefail

readonly EXPECTED_GNOME_MAJOR=48
readonly THEME_NAME="Colloid-Amber-OLED-Dark"
readonly THEME_DIR="${HOME}/.local/share/themes/${THEME_NAME}/gnome-shell"
readonly SYSTEM_RESOURCE="/usr/share/gnome-shell/gnome-shell-theme.gresource"
readonly GDM_CONFIG="/etc/gdm3/greeter.dconf-defaults"
readonly GDM_GENERATOR="/usr/share/gdm/generate-config"
readonly BACKUP_ROOT="/var/backups/amber-black-gdm"
readonly STATE_DIR="${XDG_STATE_HOME:-${HOME}/.local/state}/amber-black-gdm"
readonly STATE_FILE="${STATE_DIR}/installed-resource"

readonly -a STOCK_FILES=(
  calendar-today-light.svg
  calendar-today.svg
  gnome-shell-dark.css
  gnome-shell-high-contrast.css
  gnome-shell-light.css
  gnome-shell-start.svg
  pad-osd.css
  workspace-placeholder.svg
)

readonly -a COLLOID_ASSETS=(
  calendar-arrow-left.svg
  calendar-arrow-right.svg
  calendar-today.svg
  checkbox-dark.svg
  checkbox-off-active.svg
  checkbox-off-hover.svg
  checkbox-off.svg
  checkbox.svg
  dash-placeholder.svg
  noise-texture.svg
  process-working.svg
  toggle-off.svg
  toggle-on-dark.svg
  toggle-on.svg
)

WORK_DIR=""
BUILT_RESOURCE=""
RESOURCE_KIND=""
PACKAGE_VERSION=""
PACKAGE_MD5=""
PRIVILEGE_MODE=""

note() {
  printf '%s\n' "$*"
}

die() {
  printf 'ERROR: %s\n' "$*" >&2
  exit 1
}

cleanup() {
  if [[ -n "${WORK_DIR}" && -d "${WORK_DIR}" ]]; then
    rm -rf -- "${WORK_DIR}"
  fi
}

trap cleanup EXIT

require_command() {
  command -v "$1" >/dev/null 2>&1 || die "Required command not found: $1"
}

init_privilege() {
  if sudo -n true 2>/dev/null; then
    PRIVILEGE_MODE="sudo-noninteractive"
  elif [[ -n "${DISPLAY:-}" ]] && command -v pkexec >/dev/null 2>&1; then
    note "Authorize the installation in the GNOME system dialog."
    pkexec /usr/bin/true || die "System authorization was cancelled."
    PRIVILEGE_MODE="pkexec"
  else
    sudo -v
    PRIVILEGE_MODE="sudo"
  fi
}

as_root() {
  local command_path

  case "${PRIVILEGE_MODE}" in
    pkexec)
      if [[ "$1" == /* ]]; then
        command_path="$1"
      else
        command_path="$(type -P "$1")" || die "Root command not found: $1"
      fi
      pkexec "${command_path}" "${@:2}"
      ;;
    sudo-noninteractive)
      sudo -n "$@"
      ;;
    sudo)
      sudo "$@"
      ;;
    *)
      die "Privilege mode is not initialized."
      ;;
  esac
}

package_version() {
  dpkg-query -W -f='${Version}' "$1" 2>/dev/null
}

compiler_path() {
  local compiler location

  if compiler="$(command -v glib-compile-resources 2>/dev/null)"; then
    printf '%s\n' "${compiler}"
    return
  fi

  require_command flatpak
  location="$(flatpak info --show-location org.gnome.Platform//50 2>/dev/null)" ||
    die "GNOME Platform 50 is not installed."
  compiler="${location}/files/bin/glib-compile-resources"
  [[ -x "${compiler}" ]] || die "glib-compile-resources is missing from GNOME Platform 50."
  printf '%s\n' "${compiler}"
}

print_expected_stock() {
  local file
  for file in "${STOCK_FILES[@]}"; do
    printf '/org/gnome/shell/theme/%s\n' "${file}"
  done | sort
}

print_expected_custom() {
  local asset
  print_expected_stock
  for asset in "${COLLOID_ASSETS[@]}"; do
    printf '/org/gnome/shell/theme/assets/%s\n' "${asset}"
  done
}

detect_resource_kind() {
  local current_md5 current_sha state_version state_sha actual expected

  PACKAGE_VERSION="$(package_version gnome-shell-common)" ||
    die "gnome-shell-common is not installed."
  PACKAGE_MD5="$(awk '$2 == "usr/share/gnome-shell/gnome-shell-theme.gresource" {print $1}' \
    /var/lib/dpkg/info/gnome-shell-common.md5sums)"
  [[ -n "${PACKAGE_MD5}" ]] || die "The package resource checksum is missing."

  current_md5="$(md5sum "${SYSTEM_RESOURCE}" | awk '{print $1}')"
  actual="$(gresource list "${SYSTEM_RESOURCE}" | sort)"

  if [[ "${current_md5}" == "${PACKAGE_MD5}" ]]; then
    expected="$(print_expected_stock)"
    [[ "${actual}" == "${expected}" ]] ||
      die "The stock GNOME resource layout is not compatible."
    RESOURCE_KIND="stock"
    return
  fi

  [[ -r "${STATE_FILE}" ]] ||
    die "The GNOME resource is modified by an unknown source; refusing to overwrite it."
  read -r state_version state_sha < "${STATE_FILE}"
  current_sha="$(sha256sum "${SYSTEM_RESOURCE}" | awk '{print $1}')"
  [[ "${state_version}" == "${PACKAGE_VERSION}" && "${state_sha}" == "${current_sha}" ]] ||
    die "The GNOME resource does not match this installer's recorded state."

  expected="$(print_expected_custom | sort)"
  [[ "${actual}" == "${expected}" ]] ||
    die "The installed Amber Black resource layout is not compatible."
  RESOURCE_KIND="installed"
}

check_versions() {
  local shell_version gdm_version

  shell_version="$(gnome-shell --version | awk '{print $3}')"
  gdm_version="$(package_version gdm3)" || die "gdm3 is not installed."

  [[ "${shell_version%%.*}" == "${EXPECTED_GNOME_MAJOR}" ]] ||
    die "GNOME Shell ${shell_version} is unsupported; expected major version ${EXPECTED_GNOME_MAJOR}."
  [[ "${gdm_version%%.*}" == "${EXPECTED_GNOME_MAJOR}" ]] ||
    die "GDM ${gdm_version} is unsupported; expected major version ${EXPECTED_GNOME_MAJOR}."
}

sanitize_css() {
  local css="$1"

  sed -i \
    -e 's/#5bd3f8/#ffb900/gI' \
    -e 's/#f44336/#ffb900/gI' \
    -e 's/#ffd600/#ffb900/gI' \
    -e 's/rgb(139\.9122807018, 224\.1228070175, 250\.0877192982)/#ffb900/g' \
    -e 's/rgb(42\.0877192982, 197\.8771929825, 245\.9122807018)/#ffb900/g' \
    -e 's/rgb(245\.3231132075, 89\.6132075472, 78\.1768867925)/#ffb900/g' \
    -e 's/rgb(242\.1476415094, 35\.341509434, 20\.1523584906)/#ffb900/g' \
    -e 's/rgba(91, 211, 248, 0\.15)/#ffb900/g' \
    -e 's/rgba(91, 211, 248, 0\.25)/#ffb900/g' \
    -e 's/rgba(255, 214, 0, 0\.1)/#ffb900/g' \
    -e 's/rgba(255, 214, 0, 0\.35)/#332500/g' \
    "${css}"

  {
    printf '\n%s\n' '/* Amber Black overrides: solid amber interaction on an OLED base. */'
    printf '%s\n' \
      '#lockDialogGroup {' \
      '  background-color: #000000 !important;' \
      '}' \
      '' \
      '.shell-link:hover,' \
      '.shell-link:active,' \
      '.lg-dialog .shell-link:hover,' \
      '.lg-dialog .shell-link:active {' \
      '  color: #000000 !important;' \
      '  background-color: #ffb900 !important;' \
      '}' \
      '' \
      '.end-session-dialog .dialog-list-title {' \
      '  color: #000000 !important;' \
      '  background-color: #ffb900 !important;' \
      '}' \
      '' \
      '#panel .panel-button.screen-recording-indicator,' \
      '#panel .panel-button.screen-sharing-indicator,' \
      '.screenshot-ui-capture-button:cast {' \
      '  color: #000000 !important;' \
      '}' \
      '' \
      '.login-dialog StEntry:focus,' \
      '.unlock-dialog StEntry:focus {' \
      '  color: #000000 !important;' \
      '  caret-color: #000000 !important;' \
      '  background-color: #ffb900 !important;' \
      '  box-shadow: none !important;' \
      '}' \
      '' \
      '.login-dialog StEntry:focus StLabel.hint-text,' \
      '.unlock-dialog StEntry:focus StLabel.hint-text {' \
      '  color: rgba(0, 0, 0, 0.7) !important;' \
      '}' \
      '' \
      '.login-dialog .modal-dialog-button:default,' \
      '.unlock-dialog .modal-dialog-button:default,' \
      '.login-dialog .cancel-button:hover,' \
      '.login-dialog .cancel-button:focus,' \
      '.login-dialog .switch-user-button:hover,' \
      '.login-dialog .switch-user-button:focus,' \
      '.login-dialog .login-dialog-session-list-button:hover,' \
      '.login-dialog .login-dialog-session-list-button:focus {' \
      '  color: #000000 !important;' \
      '  background-color: #ffb900 !important;' \
      '}' \
      '' \
      '.login-dialog-user-list-item:selected,' \
      '.login-dialog-user-list-item:hover,' \
      '.login-dialog-user-list-item:focus,' \
      '.login-dialog-user-list-item:active,' \
      '.login-dialog-user-list:expanded .login-dialog-user-list-item:selected,' \
      '.login-dialog-user-list:expanded .login-dialog-user-list-item:hover,' \
      '.login-dialog-user-list:expanded .login-dialog-user-list-item:active {' \
      '  color: #000000 !important;' \
      '  background-color: #ffb900 !important;' \
      '}' \
      '' \
      '.login-dialog-user-list-item:selected .user-widget-label,' \
      '.login-dialog-user-list-item:hover .user-widget-label,' \
      '.login-dialog-user-list-item:focus .user-widget-label,' \
      '.login-dialog-user-list-item:active .user-widget-label {' \
      '  color: #000000 !important;' \
      '}' \
      '' \
      '.login-dialog-message-warning,' \
      '.unlock-dialog .login-dialog-message-warning {' \
      '  color: #ffb900 !important;' \
      '}'
  } >> "${css}"
}

validate_palette() {
  python3 - "${WORK_DIR}/theme" <<'PY'
import pathlib
import re
import sys

root = pathlib.Path(sys.argv[1])
paths = [root / "gnome-shell-dark.css", root / "gnome-shell-light.css", root / "pad-osd.css"]
paths.extend((root / "assets").glob("*.svg"))
allowed_hues = {(255, 185, 0), (51, 37, 0), (102, 74, 0)}
bad = []

def allowed(rgb):
    rounded = tuple(round(value) for value in rgb)
    return max(rgb) - min(rgb) < 0.0001 or rounded in allowed_hues

for path in paths:
    text = path.read_text(encoding="utf-8")
    for match in re.finditer(r"#([0-9a-fA-F]{3,8})\b", text):
        value = match.group(1)
        if len(value) in (3, 4):
            value = "".join(char * 2 for char in value)
        if len(value) not in (6, 8):
            continue
        rgb = tuple(int(value[index:index + 2], 16) for index in (0, 2, 4))
        alpha = int(value[6:8], 16) / 255 if len(value) == 8 else 1
        if not allowed(rgb) or (rgb == (255, 185, 0) and 0.04 < alpha < 0.92):
            bad.append(f"{path.name}: #{match.group(1)}")
    for match in re.finditer(r"rgba?\(([^)]*)\)", text, re.IGNORECASE):
        parts = [part.strip() for part in match.group(1).split(",")]
        if len(parts) not in (3, 4):
            continue
        try:
            rgb = tuple(float(value) for value in parts[:3])
            alpha = float(parts[3]) if len(parts) == 4 else 1
        except ValueError:
            continue
        rounded = tuple(round(value) for value in rgb)
        if not allowed(rgb) or (rounded == (255, 185, 0) and 0.04 < alpha < 0.92):
            bad.append(f"{path.name}: {match.group(0)}")

if bad:
    print("Forbidden colors found:", file=sys.stderr)
    print("\n".join(sorted(set(bad))), file=sys.stderr)
    raise SystemExit(1)
PY
}

build_resource() {
  local compiler file asset css actual expected referenced

  check_versions
  detect_resource_kind
  compiler="$(compiler_path)"

  [[ -f "${THEME_DIR}/gnome-shell.css" ]] || die "Missing ${THEME_DIR}/gnome-shell.css"
  [[ -f "${THEME_DIR}/pad-osd.css" ]] || die "Missing ${THEME_DIR}/pad-osd.css"
  grep -q '#lockDialogGroup' "${THEME_DIR}/gnome-shell.css" || die "The Colloid CSS has no lock dialog."
  grep -q '\.login-dialog' "${THEME_DIR}/gnome-shell.css" || die "The Colloid CSS has no login dialog."
  grep -qi '#ffb900' "${THEME_DIR}/gnome-shell.css" || die "The Colloid CSS has no #ffb900 accent."

  for asset in "${COLLOID_ASSETS[@]}"; do
    [[ -f "${THEME_DIR}/assets/${asset}" ]] || die "Missing Colloid asset: ${asset}"
  done

  WORK_DIR="$(mktemp -d -t amber-black-gdm.XXXXXXXX)"
  install -d "${WORK_DIR}/theme/assets"

  for file in "${STOCK_FILES[@]}"; do
    gresource extract "${SYSTEM_RESOURCE}" "/org/gnome/shell/theme/${file}" \
      > "${WORK_DIR}/theme/${file}"
  done

  cp "${THEME_DIR}/gnome-shell.css" "${WORK_DIR}/theme/gnome-shell-dark.css"
  cp "${THEME_DIR}/gnome-shell.css" "${WORK_DIR}/theme/gnome-shell-light.css"
  cp "${THEME_DIR}/pad-osd.css" "${WORK_DIR}/theme/pad-osd.css"
  for asset in "${COLLOID_ASSETS[@]}"; do
    cp "${THEME_DIR}/assets/${asset}" "${WORK_DIR}/theme/assets/${asset}"
  done

  sed -i 's/#455a64/#444444/gI' "${WORK_DIR}/theme/assets/noise-texture.svg"
  for css in "${WORK_DIR}/theme/gnome-shell-dark.css" "${WORK_DIR}/theme/gnome-shell-light.css"; do
    sanitize_css "${css}"
  done
  cmp -s "${WORK_DIR}/theme/gnome-shell-dark.css" "${WORK_DIR}/theme/gnome-shell-light.css" ||
    die "The OLED light and dark CSS files differ."

  {
    printf '%s\n' '<?xml version="1.0" encoding="UTF-8"?>' '<gresources>' \
      '  <gresource prefix="/org/gnome/shell/theme">'
    for file in "${STOCK_FILES[@]}"; do
      printf '    <file>%s</file>\n' "${file}"
    done
    for asset in "${COLLOID_ASSETS[@]}"; do
      printf '    <file>assets/%s</file>\n' "${asset}"
    done
    printf '%s\n' '  </gresource>' '</gresources>'
  } > "${WORK_DIR}/gnome-shell-theme.gresource.xml"

  BUILT_RESOURCE="${WORK_DIR}/gnome-shell-theme.gresource"
  "${compiler}" --sourcedir="${WORK_DIR}/theme" \
    --target="${BUILT_RESOURCE}" "${WORK_DIR}/gnome-shell-theme.gresource.xml"

  actual="$(gresource list "${BUILT_RESOURCE}" | sort)"
  expected="$(print_expected_custom | sort)"
  [[ "${actual}" == "${expected}" ]] || die "The compiled resource layout is incomplete."

  for file in calendar-today-light.svg calendar-today.svg \
    gnome-shell-high-contrast.css gnome-shell-start.svg workspace-placeholder.svg; do
    gresource extract "${BUILT_RESOURCE}" "/org/gnome/shell/theme/${file}" |
      cmp -s - "${WORK_DIR}/theme/${file}" ||
      die "The compiled resource changed the stock fallback: ${file}"
  done

  while IFS= read -r referenced; do
    [[ -f "${WORK_DIR}/theme/${referenced}" ]] || die "Missing referenced asset: ${referenced}"
  done < <(grep -oE 'assets/[A-Za-z0-9._-]+' \
    "${WORK_DIR}/theme/gnome-shell-dark.css" | sort -u)

  validate_palette
  grep -q '#000000' "${WORK_DIR}/theme/gnome-shell-dark.css" || die "Pure black is missing."
  grep -q '#ffb900' "${WORK_DIR}/theme/gnome-shell-dark.css" || die "Amber is missing."

  note "PASS: GNOME ${EXPECTED_GNOME_MAJOR}, ${RESOURCE_KIND} resource, validated Amber Black build."
  note "Build: ${BUILT_RESOURCE}"
}

prepare_backups() {
  local version_dir resource_backup backup_md5

  version_dir="${BACKUP_ROOT}/gnome-shell-common-${PACKAGE_VERSION}"
  resource_backup="${version_dir}/gnome-shell-theme.gresource.stock"

  as_root install -d -o root -g root -m 0700 "${BACKUP_ROOT}" "${version_dir}"

  if ! as_root test -f "${resource_backup}"; then
    [[ "${RESOURCE_KIND}" == "stock" ]] ||
      die "The stock resource backup is missing for ${PACKAGE_VERSION}."
    as_root install -o root -g root -m 0600 "${SYSTEM_RESOURCE}" "${resource_backup}"
  fi

  backup_md5="$(as_root md5sum "${resource_backup}" | awk '{print $1}')"
  [[ "${backup_md5}" == "${PACKAGE_MD5}" ]] ||
    die "The stock resource backup does not match the installed package."

  if ! as_root test -f "${BACKUP_ROOT}/greeter.dconf-defaults.original"; then
    as_root install -o root -g root -m 0600 "${GDM_CONFIG}" \
      "${BACKUP_ROOT}/greeter.dconf-defaults.original"
  fi
}

rollback_failed_install() {
  printf '%s\n' "Install failed; restoring the previous GDM state." >&2
  as_root install -o root -g root -m 0644 \
    "${WORK_DIR}/resource.preinstall" \
    "${SYSTEM_RESOURCE}.amber-black-rollback"
  as_root mv -fT "${SYSTEM_RESOURCE}.amber-black-rollback" "${SYSTEM_RESOURCE}"
  as_root install -o root -g root -m 0644 "${WORK_DIR}/greeter.preinstall" \
    "${GDM_CONFIG}.amber-black-rollback"
  as_root mv -fT "${GDM_CONFIG}.amber-black-rollback" "${GDM_CONFIG}"
  as_root "${GDM_GENERATOR}" || true
}

install_theme() {
  local config_stage installed_sha state_stage

  build_resource
  [[ "$(grep -c '^logo=' "${GDM_CONFIG}")" == 1 ]] ||
    die "Expected exactly one GDM logo setting."
  cp "${GDM_CONFIG}" "${WORK_DIR}/greeter.preinstall"
  cp "${SYSTEM_RESOURCE}" "${WORK_DIR}/resource.preinstall"
  config_stage="${WORK_DIR}/greeter.dconf-defaults"
  sed "s|^logo=.*|logo=''|" "${GDM_CONFIG}" > "${config_stage}"
  installed_sha="$(sha256sum "${BUILT_RESOURCE}" | awk '{print $1}')"
  install -d -m 0700 "${STATE_DIR}"
  state_stage="${STATE_FILE}.new.$$"
  printf '%s %s\n' "${PACKAGE_VERSION}" "${installed_sha}" > "${state_stage}"
  chmod 0600 "${state_stage}"

  note "The build passed. Requesting authorization for backup and GDM installation."
  init_privilege
  prepare_backups

  if ! {
    as_root install -o root -g root -m 0644 "${BUILT_RESOURCE}" \
      "${SYSTEM_RESOURCE}.amber-black-new" &&
    as_root mv -fT "${SYSTEM_RESOURCE}.amber-black-new" "${SYSTEM_RESOURCE}" &&
    as_root install -o root -g root -m 0644 "${config_stage}" \
      "${GDM_CONFIG}.amber-black-new" &&
    as_root mv -fT "${GDM_CONFIG}.amber-black-new" "${GDM_CONFIG}" &&
    as_root "${GDM_GENERATOR}" &&
    mv -fT "${state_stage}" "${STATE_FILE}"
  }; then
    rollback_failed_install
    rm -f -- "${state_stage}"
    die "The installation was rolled back."
  fi

  note "PASS: Amber Black GDM is installed."
  note "Log out or reboot when ready. GDM was not restarted."
}

restore_theme() {
  local version version_dir resource_backup current_md5 original_logo config_stage restore_resource

  check_versions
  detect_resource_kind
  version="${PACKAGE_VERSION}"
  version_dir="${BACKUP_ROOT}/gnome-shell-common-${version}"
  resource_backup="${version_dir}/gnome-shell-theme.gresource.stock"

  WORK_DIR="$(mktemp -d -t amber-black-gdm-restore.XXXXXXXX)"
  cp "${SYSTEM_RESOURCE}" "${WORK_DIR}/resource.preinstall"
  cp "${GDM_CONFIG}" "${WORK_DIR}/greeter.preinstall"

  note "Requesting authorization to restore the matching stock GDM files."
  init_privilege

  restore_resource=""
  if as_root test -f "${resource_backup}"; then
    [[ "$(as_root md5sum "${resource_backup}" | awk '{print $1}')" == "${PACKAGE_MD5}" ]] ||
      die "The backup does not match gnome-shell-common ${version}."
    restore_resource="${resource_backup}"
  else
    current_md5="$(md5sum "${SYSTEM_RESOURCE}" | awk '{print $1}')"
    [[ "${current_md5}" == "${PACKAGE_MD5}" ]] ||
      die "No matching stock resource backup exists for ${version}."
  fi

  as_root test -f "${BACKUP_ROOT}/greeter.dconf-defaults.original" ||
    die "The original GDM configuration backup is missing."
  original_logo="$(as_root grep '^logo=' "${BACKUP_ROOT}/greeter.dconf-defaults.original")"
  [[ -n "${original_logo}" && "$(grep -c '^logo=' "${GDM_CONFIG}")" == 1 ]] ||
    die "The saved GDM logo setting cannot be restored safely."
  config_stage="${WORK_DIR}/greeter.dconf-defaults"
  sed "s|^logo=.*|${original_logo}|" "${GDM_CONFIG}" > "${config_stage}"

  if ! {
    if [[ -n "${restore_resource}" ]]; then
      as_root install -o root -g root -m 0644 "${restore_resource}" \
        "${SYSTEM_RESOURCE}.amber-black-new" &&
      as_root mv -fT "${SYSTEM_RESOURCE}.amber-black-new" "${SYSTEM_RESOURCE}"
    fi
    as_root install -o root -g root -m 0644 "${config_stage}" \
      "${GDM_CONFIG}.amber-black-new" &&
    as_root mv -fT "${GDM_CONFIG}.amber-black-new" "${GDM_CONFIG}" &&
    as_root "${GDM_GENERATOR}"
  }; then
    rollback_failed_install
    die "The restore failed and the previous GDM state was recovered."
  fi

  rm -f -- "${STATE_FILE}"
  note "PASS: Stock GDM files are restored."
  note "Log out or reboot when ready. GDM was not restarted."
}

usage() {
  printf 'Usage: %s {check|install|restore}\n' "${0##*/}"
}

main() {
  [[ "${EUID}" -ne 0 ]] || die "Run this script as the desktop user, not as root."
  require_command awk
  require_command dpkg-query
  require_command gnome-shell
  require_command gresource
  require_command md5sum
  require_command python3
  require_command grep
  require_command sha256sum

  case "${1:-}" in
    check)
      build_resource
      ;;
    install)
      install_theme
      ;;
    restore)
      restore_theme
      ;;
    *)
      usage >&2
      exit 2
      ;;
  esac
}

main "$@"
