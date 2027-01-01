#!/usr/bin/env bash
# Linux Network Setup (LNS) v0.2.4-dev
# Offline-first local-console network bootstrap for Ubuntu Server 24.04 LTS.
set -Eeuo pipefail
IFS=$'\n\t'

LNS_VERSION="0.2.4-dev"
NETPLAN_DIR="${LNS_NETPLAN_DIR:-/etc/netplan}"
BACKUP_ROOT="${LNS_BACKUP_ROOT:-/var/backups/lns}"
CLOUD_CFG_DIR="${LNS_CLOUD_CFG_DIR:-/etc/cloud/cloud.cfg.d}"
LNS_NETPLAN_FILE="${NETPLAN_DIR}/99-lns.yaml"
CLOUD_DISABLE_FILE="${CLOUD_CFG_DIR}/99-lns-disable-network-config.cfg"
BACKUP_DIR=""
TAKEOVER_EXISTING="no"

log() { printf '[LNS] %s\n' "$*"; }
warn() { printf '[LNS] WARNING: %s\n' "$*" >&2; }
die() { printf '[LNS] ERROR: %s\n' "$*" >&2; exit 1; }
have() { command -v "$1" >/dev/null 2>&1; }

usage() {
cat <<EOF
Linux Network Setup ${LNS_VERSION}

Interactive:
  sudo bash lns.sh

CLI:
  sudo bash lns.sh --interface ens160 --ip 192.168.2.52/24 \
    [--gateway 192.168.2.1] [--dns 1.1.1.1,8.8.8.8]

Options:
  --interface NAME       Network interface
  --ip CIDR              Static IPv4 address/prefix
  --gateway IPv4         Optional default gateway
  --dns LIST             Optional comma-separated IPv4 DNS servers
  --vlan ID              Optional guest VLAN ID (1-4094)
  --renderer NAME        networkd (default) or NetworkManager
  --takeover-existing    Back up and temporarily disable existing Netplan YAML
  --dry-run              Preview only; do not write or apply
  --list-interfaces      List interfaces
  --restore              Restore the latest checksummed LNS snapshot (local console only)
  --version              Show version
  -h, --help             Show help

Target: Ubuntu Server 24.04 LTS. No internet or package installation required.
EOF
}

is_ipv4() {
  local ip="$1" a b c d oct
  [[ "$ip" =~ ^([0-9]{1,3}\.){3}[0-9]{1,3}$ ]] || return 1
  IFS=. read -r a b c d <<< "$ip"
  for oct in "$a" "$b" "$c" "$d"; do
    (( 10#$oct <= 255 )) || return 1
  done
}
valid_cidr() {
  local addr="${1%/*}" prefix
  [[ "$1" == */* ]] || return 1
  prefix="${1##*/}"
  is_ipv4 "$addr" || return 1
  [[ "$prefix" =~ ^[0-9]{1,2}$ ]] && (( 10#$prefix >= 1 && 10#$prefix <= 32 ))
}

prefix_to_mask() {
  local bits=$((10#$1)) mask="" oct i
  for i in 1 2 3 4; do
    if (( bits >= 8 )); then oct=255; bits=$((bits-8))
    elif (( bits > 0 )); then oct=$((256 - (1 << (8-bits)))); bits=0
    else oct=0
    fi
    mask+="${mask:+.}${oct}"
  done
  printf '%s\n' "$mask"
}
read_ipv4_cidr() {
  local raw addr prefix choice
  while true; do
    read -r -p "IPv4 address (e.g. 192.168.2.52 or 192.168.2.52/24): " raw
    raw="${raw//[[:space:]]/}"
    if [[ "$raw" == */* ]]; then
      if valid_cidr "$raw"; then printf '%s\n' "$raw"; return 0; fi
      warn "Invalid IPv4/CIDR. Example: 192.168.2.52/24"
      continue
    fi
    if ! is_ipv4 "$raw"; then
      warn "Invalid IPv4 address. Example: 192.168.2.52"
      continue
    fi
    addr="$raw"
    printf '\nSubnet prefix length:\n' >&2
    printf '  1) /24 - 255.255.255.0 (most common)\n' >&2
    printf '  2) /16 - 255.255.0.0\n' >&2
    printf '  3) /8  - 255.0.0.0\n' >&2
    printf '  4) Custom prefix (1-32)\n' >&2
    read -r -p "Select prefix [1-4] (default 1): " choice
    choice="${choice:-1}"
    case "$choice" in
      1) prefix=24 ;;
      2) prefix=16 ;;
      3) prefix=8 ;;
      4)
        while true; do
          read -r -p "Enter custom prefix length (1-32): " prefix
          if [[ "$prefix" =~ ^[0-9]{1,2}$ ]] && (( 10#$prefix >= 1 && 10#$prefix <= 32 )); then break; fi
          warn "Prefix must be a number from 1 to 32."
        done
        ;;
      *) warn "Choose 1, 2, 3 or 4."; continue ;;
    esac
    printf '%s/%s\n' "$addr" "$prefix"
    return 0
  done
}
valid_interface() { [[ "$1" =~ ^[a-zA-Z0-9_.:-]{1,15}$ ]]; }
list_interfaces() {
  ip -o link show | awk -F': ' '$2 != "lo" { sub(/@.*/, "", $2); print $2 }'
}
validate_dns() {
  local item
  local -a servers
  [[ -n "$1" ]] || return 0
  IFS=',' read -r -a servers <<< "$1"
  (("${#servers[@]}" > 0)) || return 1
  for item in "${servers[@]}"; do is_ipv4 "$item" || return 1; done
}
detect_os() {
  [[ -r /etc/os-release ]] || die "Cannot read /etc/os-release."
  # shellcheck disable=SC1091
  . /etc/os-release
  [[ "${ID:-}" == ubuntu && "${VERSION_ID:-}" == 24.04 ]] ||
    die "Unsupported OS: ${PRETTY_NAME:-unknown}. This development build targets Ubuntu Server 24.04."
}
check_prerequisites() {
  (( EUID == 0 )) || die "Run from the local console with sudo: sudo bash lns.sh"
  have ip || die "iproute2 is missing. LNS will not install packages offline."
  have netplan || die "Netplan is missing. LNS will not install packages offline."
  have script || die "The util-linux script command is required for a real interactive Netplan terminal."
  have systemctl || die "systemctl is required."
  [[ "$(ps -p 1 -o comm= 2>/dev/null | tr -d ' ')" == systemd ]] ||
    die "systemd is not PID 1."
}
validate_inputs() {
  local iface="$1" cidr="$2" gateway="$3" dns="$4" vlan="$5" renderer="$6"
  valid_interface "$iface" || die "Invalid interface name."
  ip link show dev "$iface" >/dev/null 2>&1 || die "Interface '$iface' does not exist."
  valid_cidr "$cidr" || die "Invalid IPv4 CIDR address."
  [[ -z "$gateway" ]] || is_ipv4 "$gateway" || die "Invalid IPv4 gateway."
  validate_dns "$dns" || die "Invalid DNS list. Use comma-separated IPv4 addresses."
  if [[ -n "$vlan" ]]; then
    [[ "$vlan" =~ ^[0-9]{1,4}$ ]] && (( 10#$vlan >= 1 && 10#$vlan <= 4094 )) ||
      die "VLAN ID must be between 1 and 4094."
  fi
  [[ "$renderer" == networkd || "$renderer" == NetworkManager ]] || die "Renderer must be networkd or NetworkManager."
  if [[ "$renderer" == NetworkManager ]] && ! have nmcli; then
    die "NetworkManager renderer selected but nmcli is not installed."
  fi
}
make_yaml() {
  local parent="$1" cidr="$2" gateway="$3" dns_csv="$4" vlan="$5" renderer="$6"
  local target="$parent" item
  local -a servers=()
  [[ -n "$vlan" ]] && target="${parent}.${vlan}"
  [[ -n "$dns_csv" ]] && IFS=',' read -r -a servers <<< "$dns_csv"

  cat <<EOF
# Generated by Linux Network Setup ${LNS_VERSION}
network:
  version: 2
  renderer: ${renderer}
  ethernets:
    ${parent}:
      dhcp4: false
      dhcp6: false
EOF
  if [[ -n "$vlan" ]]; then
    cat <<EOF
  vlans:
    ${target}:
      id: ${vlan}
      link: ${parent}
      dhcp4: false
      dhcp6: false
      addresses:
        - ${cidr}
EOF
    if [[ -n "$gateway" ]]; then
      cat <<EOF
      routes:
        - to: default
          via: ${gateway}
EOF
    fi
    if (("${#servers[@]}")); then
      printf '      nameservers:\n        addresses:\n'
      for item in "${servers[@]}"; do printf '          - %s\n' "$item"; done
    fi
  else
    cat <<EOF
      addresses:
        - ${cidr}
EOF
    if [[ -n "$gateway" ]]; then
      cat <<EOF
      routes:
        - to: default
          via: ${gateway}
EOF
    fi
    if (("${#servers[@]}")); then
      printf '      nameservers:\n        addresses:\n'
      for item in "${servers[@]}"; do printf '          - %s\n' "$item"; done
    fi
  fi
}
create_backup() {
  local stamp
  stamp="$(date -u +%Y%m%dT%H%M%SZ)"
  mkdir -p "$BACKUP_ROOT"
  BACKUP_DIR="${BACKUP_ROOT}/${stamp}-$$"
  mkdir -m 700 "$BACKUP_DIR"
  mkdir -p "$BACKUP_DIR/netplan-snapshot" "$BACKUP_DIR/disabled-netplan"

  if [[ -d "$NETPLAN_DIR" ]]; then
    cp -a "$NETPLAN_DIR/." "$BACKUP_DIR/netplan-snapshot/"
    : > "$BACKUP_DIR/netplan-dir-existed"
  else
    : > "$BACKUP_DIR/netplan-dir-absent"
  fi

  if [[ -f "$CLOUD_DISABLE_FILE" ]]; then
    cp -a "$CLOUD_DISABLE_FILE" "$BACKUP_DIR/cloud-disable.previous"
    : > "$BACKUP_DIR/cloud-disable-existed"
  else
    : > "$BACKUP_DIR/cloud-disable-absent"
  fi

  printf 'LNS backup format 2\nVersion: %s\nCreated UTC: %s\n' "$LNS_VERSION" "$stamp" > "$BACKUP_DIR/FORMAT"
  (
    cd "$BACKUP_DIR"
    find . -type f ! -name SHA256SUMS -print0 |
      sort -z |
      xargs -0 -r sha256sum > SHA256SUMS
  )
  chmod -R go-rwx "$BACKUP_DIR"
  printf '%s\n' "$BACKUP_DIR" > "${BACKUP_ROOT}/LATEST"
  log "Backup created and checksummed: ${BACKUP_DIR}"
}

has_existing_yaml() {
  find "$NETPLAN_DIR" -maxdepth 1 -type f \( -name '*.yaml' -o -name '*.yml' \) -print -quit 2>/dev/null | grep -q .
}
verify_backup() {
  local dir="$1"
  [[ -d "$dir/netplan-snapshot" ]] || die "Backup is incomplete: netplan-snapshot is missing."
  if [[ -f "$dir/SHA256SUMS" ]]; then
    ( cd "$dir" && sha256sum -c --status SHA256SUMS ) ||
      die "Backup integrity check failed. No files were changed."
    log "Backup integrity verified."
  else
    warn "This is a legacy backup without a checksum manifest. It will require explicit RESTORE confirmation."
  fi
  if [[ -f "$dir/netplan-dir-absent" && -f "$dir/netplan-dir-existed" ]]; then
    die "Backup metadata is contradictory."
  fi
}

# Run Netplan inside a pseudo-terminal. Netplan's confirmation UI checks that
# its output is a TTY; piping it through tee makes it behave differently and
# can hide the live countdown until input is sent. util-linux `script` gives
# Netplan a PTY while mirroring output to the console and recording a transcript.
# --return propagates the child exit status; the transcript is checked separately
# because a zero exit status alone does not prove that the operator accepted.
run_netplan_try() {
  local output rc
  output="$(mktemp)" || die "Could not create Netplan transcript."
  if script --quiet --return --command 'netplan try --timeout 120' "$output"; then
    rc=0
  else
    rc=$?
  fi
  if (( rc == 0 )) && grep -Fq "Configuration accepted." "$output"; then
    rm -f -- "$output"
    return 0
  fi
  if grep -Eiq 'reverting|timed out|timeout|cancel' "$output"; then
    warn "Netplan reverted or timed out; explicit confirmation was not received."
  else
    warn "Netplan try did not provide explicit confirmation (exit=$rc)."
  fi
  rm -f -- "$output"
  return 1
}

restore_snapshot_files() {
  local dir="$1"
  [[ -d "$dir/netplan-snapshot" ]] || die "Cannot restore: snapshot directory is missing."
  rm -rf -- "$NETPLAN_DIR"
  mkdir -p "$(dirname "$NETPLAN_DIR")"
  if [[ -f "$dir/netplan-dir-existed" ]]; then
    mkdir -p "$NETPLAN_DIR"
    cp -a "$dir/netplan-snapshot/." "$NETPLAN_DIR/"
  fi
  if [[ -f "$dir/cloud-disable-existed" || -f "$dir/cloud-disable.previous" ]]; then
    mkdir -p "$(dirname "$CLOUD_DISABLE_FILE")"
    cp -a "$dir/cloud-disable.previous" "$CLOUD_DISABLE_FILE"
  else
    rm -f -- "$CLOUD_DISABLE_FILE"
  fi
  netplan generate || die "Snapshot restored on disk, but netplan generate failed. Manual recovery required."
  netplan apply || die "Snapshot restored on disk, but netplan apply failed. Manual recovery required."
  log "Snapshot restored and netplan apply completed."
}

restore_latest() {
  local dir safety stamp stage oldnet cloud_tmp answer
  [[ -r "${BACKUP_ROOT}/LATEST" ]] || die "No LNS backup found."
  dir="$(<"${BACKUP_ROOT}/LATEST")"
  [[ "$dir" == "${BACKUP_ROOT}/"* && -d "$dir" ]] || die "Invalid backup reference."
  verify_backup "$dir"

  printf '\n========== Restore preview ==========\n'
  printf 'Backup: %s\n' "$dir"
  printf 'Netplan snapshot: %s\n' "$([[ -f "$dir/netplan-dir-existed" ]] && echo 'directory existed' || echo 'directory absent')"
  printf 'Cloud-init override: %s\n' "$([[ -f "$dir/cloud-disable-existed" || -f "$dir/cloud-disable.previous" ]] && echo 'restore previous file' || echo 'remove LNS override')"
  printf '\nWARNING: Restoring network settings may disconnect SSH.\n'
  read -r -p "Type RESTORE to continue from the local VM console: " answer
  [[ "$answer" == RESTORE ]] || die "Restore cancelled."

  stamp="$(date -u +%Y%m%dT%H%M%SZ)"
  mkdir -p "$BACKUP_ROOT"
  safety="${BACKUP_ROOT}/restore-safety-${stamp}-$$"
  mkdir -m 700 "$safety"
  mkdir -p "$safety/netplan-current"
  if [[ -d "$NETPLAN_DIR" ]]; then
    cp -a "$NETPLAN_DIR/." "$safety/netplan-current/"
    : > "$safety/netplan-dir-existed"
  else
    : > "$safety/netplan-dir-absent"
  fi
  if [[ -f "$CLOUD_DISABLE_FILE" ]]; then
    cp -a "$CLOUD_DISABLE_FILE" "$safety/cloud-disable.current"
    : > "$safety/cloud-disable-existed"
  else
    : > "$safety/cloud-disable-absent"
  fi
  log "Current configuration safety copy: $safety"

  stage="${NETPLAN_DIR}.lns-restore.$$"
  oldnet="${NETPLAN_DIR}.lns-before-restore.$$"
  cloud_tmp="${CLOUD_DISABLE_FILE}.lns-restore.$$"
  rm -rf -- "$stage" "$oldnet"
  mkdir -p "$(dirname "$NETPLAN_DIR")" "$(dirname "$CLOUD_DISABLE_FILE")"

  if [[ -f "$dir/netplan-dir-existed" ]]; then
    mkdir -p "$stage"
    cp -a "$dir/netplan-snapshot/." "$stage/"
  fi

  if [[ -d "$NETPLAN_DIR" ]]; then mv -- "$NETPLAN_DIR" "$oldnet"; fi
  if [[ -f "$dir/netplan-dir-existed" ]]; then
    mv -- "$stage" "$NETPLAN_DIR"
  else
    mkdir -p "$NETPLAN_DIR"
  fi

  if [[ -f "$dir/cloud-disable-existed" || -f "$dir/cloud-disable.previous" ]]; then
    cp -a "$dir/cloud-disable.previous" "$cloud_tmp"
    mv -f -- "$cloud_tmp" "$CLOUD_DISABLE_FILE"
  else
    rm -f -- "$CLOUD_DISABLE_FILE"
  fi

  if ! netplan generate; then
    warn "Restored snapshot failed validation; reverting to the pre-restore safety copy."
    rm -rf -- "$NETPLAN_DIR"
    if [[ -f "$safety/netplan-dir-existed" ]]; then
      mkdir -p "$NETPLAN_DIR"
      cp -a "$safety/netplan-current/." "$NETPLAN_DIR/"
    fi
    if [[ -f "$safety/cloud-disable-existed" ]]; then
      cp -a "$safety/cloud-disable.current" "$CLOUD_DISABLE_FILE"
    else
      rm -f -- "$CLOUD_DISABLE_FILE"
    fi
    netplan generate || warn "Safety-copy Netplan validation also failed; inspect from the VM console."
    rm -rf -- "$oldnet" "$stage" "$cloud_tmp"
    die "Restore aborted. Current configuration was put back from $safety."
  fi

  log "Snapshot passes netplan generate."
  log "Applying restored configuration with netplan try (120 seconds)."
  log "Confirm only from the local VM console."
  if run_netplan_try; then
    rm -rf -- "$oldnet" "$stage" "$cloud_tmp"
    log "Restore accepted. Previous LNS configuration has been replaced by the selected snapshot."
    log "Safety copy retained at: $safety"
  else
    warn "Restore was not confirmed. Reinstating the pre-restore configuration."
    rm -rf -- "$NETPLAN_DIR"
    if [[ -f "$safety/netplan-dir-existed" ]]; then
      mkdir -p "$NETPLAN_DIR"
      cp -a "$safety/netplan-current/." "$NETPLAN_DIR/"
    fi
    if [[ -f "$safety/cloud-disable-existed" ]]; then
      cp -a "$safety/cloud-disable.current" "$CLOUD_DISABLE_FILE"
    else
      rm -f "$CLOUD_DISABLE_FILE"
    fi
    if netplan generate && netplan apply; then
      log "Pre-restore safety configuration reapplied."
    else
      die "CRITICAL: Could not reapply pre-restore safety configuration. Inspect $safety from the VM console."
    fi
    rm -rf -- "$oldnet" "$stage" "$cloud_tmp"
    die "Restore was not confirmed; pre-restore configuration reinstated."
  fi
}

apply_config() {
  local iface="$1" cidr="$2" gateway="$3" dns="$4" vlan="$5" renderer="$6" dry="$7" takeover="$8"
  local yaml
  yaml="$(make_yaml "$iface" "$cidr" "$gateway" "$dns" "$vlan" "$renderer")"
  printf '\n========== Netplan configuration preview ==========\n%s\n' "$yaml"
  [[ "$dry" == yes ]] && return 0

  if has_existing_yaml && [[ "$takeover" != yes ]]; then
    die "Existing Netplan YAML detected. Review it, then rerun with --takeover-existing to back it up and disable it. LNS will not silently overwrite it."
  fi

  create_backup
  mkdir -p "$NETPLAN_DIR"
  if has_existing_yaml; then
    shopt -s nullglob
    local f
    for f in "$NETPLAN_DIR"/*.yaml "$NETPLAN_DIR"/*.yml; do
      [[ -f "$f" ]] || continue
      mv -- "$f" "$BACKUP_DIR/disabled-netplan/"
    done
    shopt -u nullglob
  fi

  mkdir -p "$CLOUD_CFG_DIR"
  cat > "$CLOUD_DISABLE_FILE" <<'EOF'
# Managed by Linux Network Setup (LNS).
network: {config: disabled}
EOF

  local tmp="${LNS_NETPLAN_FILE}.tmp.$$"
  printf '%s\n' "$yaml" > "$tmp"
  chmod 600 "$tmp"
  mv -f -- "$tmp" "$LNS_NETPLAN_FILE"

  if ! netplan generate; then
    warn "Netplan validation failed. Removing LNS file and restoring disabled YAML."
    rm -f "$LNS_NETPLAN_FILE"
    restore_latest
    die "Configuration was not applied."
  fi

  log "Applying with netplan try (120-second confirmation window)."
  log "Confirm at the local VM console."
  if run_netplan_try; then
    log "Network configuration accepted."
    log "Configuration file: ${LNS_NETPLAN_FILE}"
    log "Backup: ${BACKUP_DIR}"
  else
    warn "Configuration was not explicitly accepted. Restoring the pre-change snapshot."
    restore_snapshot_files "$BACKUP_DIR"
    die "Configuration was not accepted; previous configuration restored."
  fi
}
configure_ssh() {
  local answer status
  printf '\n========== SSH configuration ==========\n'
  if ! have systemctl; then return 0; fi
  if ! dpkg-query -W -f='${Status}' openssh-server 2>/dev/null | grep -q 'install ok installed'; then
    warn "openssh-server is not installed. LNS is offline and will not install packages."
    return 0
  fi
  if systemctl is-active --quiet ssh; then status="active"; else status="inactive"; fi
  log "OpenSSH Server is installed; current service state: ${status}."
  read -r -p "Enable SSH at boot and start it now? [y/N]: " answer
  case "${answer,,}" in
    y|yes)
      systemctl enable --now ssh || { warn "Could not enable/start SSH."; return 1; }
      log "SSH service is enabled and running."
      if have ufw && ufw status 2>/dev/null | grep -q '^Status: active'; then
        read -r -p "UFW is active. Allow the OpenSSH profile? [y/N]: " answer
        case "${answer,,}" in
          y|yes) ufw allow OpenSSH || warn "Could not add UFW OpenSSH rule." ;;
          *) log "UFW was not changed. SSH may remain blocked by firewall." ;;
        esac
      fi
      ;;
    *) log "SSH settings left unchanged." ;;
  esac
}
interactive() {
  local iface cidr gateway dns vlan renderer takeover
  mapfile -t interfaces < <(list_interfaces)
  (("${#interfaces[@]}")) || die "No network interfaces found."
  printf '\nLinux Network Setup %s\n\nDetected interfaces:\n' "$LNS_VERSION"
  local i
  for i in "${!interfaces[@]}"; do printf '  %d) %s\n' "$((i+1))" "${interfaces[$i]}"; done
  while true; do
    read -r -p "Select interface [1-${#interfaces[@]}]: " i
    if [[ "$i" =~ ^[0-9]+$ ]] && (( i >= 1 && i <= ${#interfaces[@]} )); then break; fi
    warn "Invalid selection. Enter a number from 1 to ${#interfaces[@]}."
  done
  iface="${interfaces[$((i-1))]}"
  cidr="$(read_ipv4_cidr)"
  read -r -p "Default gateway IPv4 (e.g. 192.168.2.1, blank for none): " gateway
  read -r -p "DNS servers, comma-separated (default 1.1.1.1,8.8.8.8; type 'none' for none): " dns
  if [[ "${dns,,}" == "none" ]]; then dns=""; elif [[ -z "$dns" ]]; then dns="1.1.1.1,8.8.8.8"; fi
  read -r -p "VLAN ID (1-4094; blank for no guest VLAN): " vlan
  read -r -p "Renderer [networkd/NetworkManager] (default networkd): " renderer
  renderer="${renderer:-networkd}"
  takeover="no"
  if has_existing_yaml; then
    printf '\nExisting Netplan YAML files were detected.\n'
    read -r -p "Back them up and let LNS take ownership of this interface? [y/N]: " answer
    [[ "${answer,,}" == y || "${answer,,}" == yes ]] && takeover="yes"
  fi
  validate_inputs "$iface" "$cidr" "$gateway" "$dns" "$vlan" "$renderer"
  printf '\nSelected IPv4: %s\n' "${cidr%/*}"
  printf 'Subnet prefix: /%s (%s)\n' "${cidr##*/}" "$(prefix_to_mask "${cidr##*/}")"
  printf 'Gateway: %s\n' "${gateway:-none}"
  printf 'DNS: %s\n' "${dns:-none}"
  printf 'VLAN: %s\n\n' "${vlan:-none}"
  apply_config "$iface" "$cidr" "$gateway" "$dns" "$vlan" "$renderer" no "$takeover"
  configure_ssh
}
main() {
  local iface="" cidr="" gateway="" dns="1.1.1.1,8.8.8.8" vlan="" renderer="networkd"
  local dry=no restore=no list=no takeover=no
  while (($#)); do
    case "$1" in
      --interface) (($# >= 2)) || die "--interface requires a value"; iface="$2"; shift 2 ;;
      --ip) (($# >= 2)) || die "--ip requires a value"; cidr="$2"; shift 2 ;;
      --gateway) (($# >= 2)) || die "--gateway requires a value"; gateway="$2"; shift 2 ;;
      --dns) (($# >= 2)) || die "--dns requires a value"; dns="$2"; shift 2 ;;
      --vlan) (($# >= 2)) || die "--vlan requires a value"; vlan="$2"; shift 2 ;;
      --renderer) (($# >= 2)) || die "--renderer requires a value"; renderer="$2"; shift 2 ;;
      --takeover-existing) takeover=yes; shift ;;
      --dry-run) dry=yes; shift ;;
      --restore) restore=yes; shift ;;
      --list-interfaces) list=yes; shift ;;
      --version) printf 'LNS %s\n' "$LNS_VERSION"; exit 0 ;;
      -h|--help) usage; exit 0 ;;
      *) die "Unknown option: $1" ;;
    esac
  done
  if [[ "$list" == yes ]]; then have ip || die "iproute2 missing"; list_interfaces; exit 0; fi
  check_prerequisites
  detect_os
  if [[ "$restore" == yes ]]; then restore_latest; exit 0; fi
  if [[ -z "$iface" && -z "$cidr" ]]; then interactive; exit 0; fi
  [[ -n "$iface" && -n "$cidr" ]] || die "--interface and --ip are required."
  validate_inputs "$iface" "$cidr" "$gateway" "$dns" "$vlan" "$renderer"
  apply_config "$iface" "$cidr" "$gateway" "$dns" "$vlan" "$renderer" "$dry" "$takeover"
}
if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
  main "$@"
fi
