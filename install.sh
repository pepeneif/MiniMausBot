#!/bin/sh
# MiniMausBot — instalación de un comando en un VPS pequeño.
#
#   curl -fsSL https://raw.githubusercontent.com/pepeneif/MiniMausBot/main/install.sh | sudo sh -s -- --domain maus.example.com
#   ... | sudo sh -s -- --check --domain maus.example.com    solo revisa; no cambia nada
#   ... | sudo sh -s -- --upgrade                           actualiza a la versión fijada
#   ... | sudo sh -s -- --uninstall                        detiene el servicio; conserva los datos
#
# Qué hace y qué no:
#   - Revisa el servidor antes de tocar nada.
#   - Añade swap si hay poca RAM (por defecto 2 GB; --no-swap lo desactiva).
#   - Delega la instalación real en el instalador oficial de OpenMausBot con una
#     imagen fijada. MiniMausBot no reimplementa Caddy, TLS, volúmenes ni pairing.
#   - No toca ninguna instalación de OMB-Propio-Merkle: usa su propio directorio,
#     su propio proyecto de Compose y su propio volumen.
set -eu

MINIMAUSBOT_DIR_DEFAULT=/opt/minimausbot
UPSTREAM_INSTALLER=https://raw.githubusercontent.com/milind-soni/OpenMausBot/main/deploy/install.sh
MIN_RAM_MB=1800
COMFY_RAM_MB=3800
MIN_DISK_GB=18
SWAP_MB=2048

DOMAIN=
IMAGE=
DIR=$MINIMAUSBOT_DIR_DEFAULT
MODE=install
WANT_SWAP=auto

say() { printf '%s\n' "$*"; }
die() { printf '\nMiniMausBot: %s\n' "$*" >&2; exit 1; }
note() { printf '  - %s\n' "$*"; }

usage() {
  cat <<'EOF'
Uso: install.sh [opciones]

  --domain DOMINIO   dominio con su registro A apuntando a este servidor
  --email CORREO     correo del primer admin, para entrar con código por correo
  --image IMAGEN     imagen a instalar (por defecto, la fijada en VERSION)
  --dir RUTA         dónde instalar (por defecto /opt/minimausbot)
  --check            solo revisa el servidor; no cambia nada
  --upgrade          re-ejecuta la instalación con la imagen fijada
  --uninstall        detiene el servicio y conserva los datos
  --swap             fuerza la creación de swap
  --no-swap          no crea swap
  -h, --help         esta ayuda
EOF
}

while [ $# -gt 0 ]; do
  case "$1" in
    --domain) DOMAIN=${2:-}; shift 2 ;;
    --domain=*) DOMAIN=${1#*=}; shift ;;
    --email) EMAIL=${2:-}; shift 2 ;;
    --email=*) EMAIL=${1#*=}; shift ;;
    --image) IMAGE=${2:-}; shift 2 ;;
    --image=*) IMAGE=${1#*=}; shift ;;
    --dir) DIR=${2:-}; shift 2 ;;
    --dir=*) DIR=${1#*=}; shift ;;
    --check) MODE=check; shift ;;
    --upgrade) MODE=upgrade; shift ;;
    --uninstall) MODE=uninstall; shift ;;
    --swap) WANT_SWAP=yes; shift ;;
    --no-swap) WANT_SWAP=no; shift ;;
    -h|--help) usage; exit 0 ;;
    *) die "opción desconocida: $1" ;;
  esac
done

# ---------- revisión ----------

os_name=unknown
os_version=
if [ -r /etc/os-release ]; then
  . /etc/os-release
  os_name=${ID:-unknown}
  os_version=${VERSION_ID:-}
fi

memory_mb=$(awk '/^MemTotal:/ {printf "%d", $2/1024}' /proc/meminfo)
swap_mb=$(awk '/^SwapTotal:/ {printf "%d", $2/1024}' /proc/meminfo)
arch=$(uname -m)

disk_path=$DIR
while [ ! -d "$disk_path" ]; do disk_path=$(dirname "$disk_path"); done
disk_gb=$(df -Pk "$disk_path" | awk 'NR==2 {printf "%d", $4/1048576}')

fail=0
warn() { printf '\n  FALLA: %s\n' "$*"; fail=1; }
warn_soft() { printf '\n  AVISO: %s\n' "$*"; }

say "MiniMausBot — revisión del servidor"
say ""

case "$os_name:$os_version" in
  ubuntu:22.04|ubuntu:24.04) note "Sistema: Ubuntu $os_version" ;;
  *) warn_soft "Sistema: $os_name $os_version. Lo probado es Ubuntu 22.04 o 24.04." ;;
esac

case "$arch" in
  x86_64|amd64) note "Arquitectura: $arch" ;;
  *) warn "Arquitectura $arch. Se necesita x86-64." ;;
esac

if [ "$memory_mb" -lt "$MIN_RAM_MB" ]; then
  warn "RAM: ${memory_mb} MB. El mínimo es ${MIN_RAM_MB} MB (un droplet de 512 MB no alcanza)."
else
  note "RAM: ${memory_mb} MB"
fi
if [ "$memory_mb" -lt "$COMFY_RAM_MB" ]; then
  warn_soft "Con ${memory_mb} MB conviene swap; el instalador la crea si falta."
fi
note "Swap actual: ${swap_mb} MB"

if [ "$disk_gb" -lt "$MIN_DISK_GB" ]; then
  warn "Disco libre: ${disk_gb} GB en $disk_path. Se necesitan ${MIN_DISK_GB} GB."
else
  note "Disco libre: ${disk_gb} GB"
fi

for port in 80 443; do
  if command -v ss >/dev/null 2>&1 && ss -ltn 2>/dev/null | awk '{print $4}' | grep -qE "[:.]$port$"; then
    if [ -f "$DIR/docker-compose.yml" ] || [ -f "$DIR/compose.yaml" ]; then
      note "Puerto $port en uso por esta misma instalación"
    else
      warn "Puerto $port ocupado por otro servicio."
    fi
  fi
done

if [ -z "$DOMAIN" ] && [ "$MODE" != uninstall ]; then
  warn "Falta --domain: el certificado HTTPS lo necesita."
fi

if [ "$fail" -ne 0 ]; then
  say ""
  die "no se instaló nada. Corrige lo marcado y vuelve a correr el comando."
fi
say ""
say "Revisión lista."

[ "$MODE" = check ] && exit 0

# ---------- acciones ----------

[ "$(id -u)" -eq 0 ] || die "corre con sudo."

if [ "$MODE" = uninstall ]; then
  if [ -f "$DIR/docker-compose.yml" ]; then
    ( cd "$DIR" && docker compose down ) || die "no pude detener el servicio."
    say "Detenido. Los datos siguen en $DIR/data."
  else
    say "No hay instalación en $DIR."
  fi
  exit 0
fi

# swap
if [ "$WANT_SWAP" != no ] && [ "$memory_mb" -lt "$COMFY_RAM_MB" ] && [ "$swap_mb" -lt 512 ]; then
  say "Creando ${SWAP_MB} MB de swap..."
  if [ ! -f /swapfile ]; then
    fallocate -l "${SWAP_MB}M" /swapfile 2>/dev/null || dd if=/dev/zero of=/swapfile bs=1M count="$SWAP_MB" status=none
    chmod 600 /swapfile
    mkswap /swapfile >/dev/null
  fi
  swapon /swapfile 2>/dev/null || true
  grep -q '^/swapfile ' /etc/fstab 2>/dev/null || printf '/swapfile none swap sw 0 0\n' >> /etc/fstab
  sysctl -q vm.swappiness=10 2>/dev/null || true
  say "Swap activa."
fi

command -v docker >/dev/null 2>&1 || die "falta Docker. Instálalo con https://get.docker.com y vuelve a correr esto."
docker compose version >/dev/null 2>&1 || die "falta el plugin docker compose."

if [ -z "$IMAGE" ]; then
  IMAGE=$(sed -n 's/^MINIMAUSBOT_IMAGE=//p' VERSION 2>/dev/null || true)
  if [ -z "$IMAGE" ]; then
    IMAGE=$(printf '%s' "$(wget -qO- https://raw.githubusercontent.com/pepeneif/MiniMausBot/main/VERSION 2>/dev/null || true)" | sed -n 's/^MINIMAUSBOT_IMAGE=//p')
  fi
  [ -n "$IMAGE" ] || die "no pude leer la imagen fijada en VERSION."
fi
say "Imagen: $IMAGE"

tmp=$(mktemp)
trap 'rm -f "$tmp"' EXIT
say "Descargando el instalador oficial..."
wget -qO "$tmp" "$UPSTREAM_INSTALLER" || die "no pude descargar el instalador."

say ""
say "Instalando en $DIR ..."
set -- --domain "$DOMAIN" --dir "$DIR"
[ -n "${EMAIL:-}" ] && set -- "$@" --email "$EMAIL"
OMB_INSTALL_IMAGE="$IMAGE" OMB_INSTALL_DIR="$DIR" sh "$tmp" "$@"

say ""
say "MiniMausBot quedó en https://$DOMAIN"
say "Primer acceso:"
say "  cd $DIR && sudo docker compose exec omb openmausbot pair --label \"First admin\""
