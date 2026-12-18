#!/usr/bin/env bash
# =============================================================================
# setup.sh — Instala o Neovim, o tmux e os dotfiles deste repositório.
#
# Uso local:
#   ./setup.sh [--debug] [--dry-run]
#
# Uso remoto (via curl):
#   curl -fsSL https://raw.githubusercontent.com/AnndreJunior/dotfiles/main/setup.sh \
#     | bash -s -- [--debug] [--dry-run]
#
# Distribuições suportadas: Ubuntu/Debian, Arch Linux e Fedora.
# Pré-requisitos não são instalados pelo script (exceto Neovim e tmux).
# =============================================================================
set -Eeuo pipefail

REPO_URL="${DOTFILES_REPO_URL:-https://github.com/AnndreJunior/dotfiles.git}"
REPO_BRANCH="${DOTFILES_BRANCH:-main}"
WIN32YANK_VERSION="${WIN32YANK_VERSION:-v0.1.1}"

# "true" quando o script foi iniciado a partir de um clone temporário (modo remoto).
DOTFILES_REMOTE_INSTALL="${DOTFILES_REMOTE_INSTALL:-false}"
export DOTFILES_REMOTE_INSTALL

DEBUG=false
DRY_RUN=false

# Localiza o diretório do script quando executado a partir de um arquivo.
# Em `curl | bash` BASH_SOURCE fica vazio e o modo remoto é usado.
SCRIPT_PATH="${BASH_SOURCE[0]:-}"
SCRIPT_DIR=""
if [[ -n "$SCRIPT_PATH" && -f "$SCRIPT_PATH" ]]; then
  SCRIPT_DIR="$(cd -- "$(dirname -- "$SCRIPT_PATH")" >/dev/null 2>&1 && pwd)"
fi

SUDO=()
TEMP_DIRS=()

# -----------------------------------------------------------------------------
# Log e utilidades
# -----------------------------------------------------------------------------
info() { printf '[INFO] %s\n' "$*"; }
warn() { printf '[AVISO] %s\n' "$*" >&2; }
error() { printf '[ERRO] %s\n' "$*" >&2; }
debug() { [[ "$DEBUG" == true ]] && printf '[DEBUG] %s\n' "$*" >&2 || true; }
die() {
  error "$*"
  exit 1
}

# Executa um comando respeitando --dry-run e mostrando detalhes em --debug.
run() {
  if [[ "$DEBUG" == true ]]; then
    printf '[DEBUG] $' >&2
    printf ' %q' "$@" >&2
    printf '\n' >&2
  fi
  if [[ "$DRY_RUN" == true ]]; then
    printf '[DRY-RUN]'
    printf ' %q' "$@"
    printf '\n'
    return 0
  fi
  "$@"
}

cleanup() {
  local dir
  for dir in ${TEMP_DIRS[@]+"${TEMP_DIRS[@]}"}; do
    if [[ -n "$dir" && -d "$dir" ]]; then
      debug "Removendo diretório temporário: $dir"
      rm -rf -- "$dir"
    fi
  done
}

trap cleanup EXIT
trap 'error "Falha inesperada na linha $LINENO (comando: $BASH_COMMAND)"' ERR

usage() {
  cat <<'EOF'
Uso:
  ./setup.sh [--debug] [--dry-run]

Opções:
  --debug      Exibe informações detalhadas da execução.
  --dry-run    Mostra o que seria feito, sem alterar o sistema.
  -h, --help   Exibe esta ajuda.

Execução remota:
  curl -fsSL https://raw.githubusercontent.com/AnndreJunior/dotfiles/main/setup.sh \
    | bash -s -- [--debug] [--dry-run]

Variáveis de ambiente:
  DOTFILES_REPO_URL   URL do repositório (padrão: https://github.com/AnndreJunior/dotfiles.git)
  DOTFILES_BRANCH     Branch a ser clonada (padrão: main)
  WIN32YANK_VERSION   Versão do win32yank instalada no WSL (padrão: v0.1.1)
EOF
}

parse_args() {
  while (($# > 0)); do
    case "$1" in
      --debug) DEBUG=true ;;
      --dry-run) DRY_RUN=true ;;
      -h | --help)
        usage
        exit 0
        ;;
      *)
        die "Opção desconhecida: $1 (use --help para ver as opções)."
        ;;
    esac
    shift
  done
}

setup_sudo() {
  if [[ "$EUID" -eq 0 ]]; then
    SUDO=()
    return 0
  fi
  if command -v sudo >/dev/null 2>&1; then
    SUDO=(sudo)
    return 0
  fi
  if [[ "$DRY_RUN" == true ]]; then
    warn "sudo não encontrado (modo --dry-run: apenas simulação)."
    SUDO=(sudo)
    return 0
  fi
  die "sudo não encontrado; execute como root ou instale o sudo."
}

# -----------------------------------------------------------------------------
# Detecção de distribuição e instalação de pacotes
# -----------------------------------------------------------------------------
detect_distro() {
  local id="" like=""
  if [[ -r /etc/os-release ]]; then
    # shellcheck disable=SC1091
    . /etc/os-release
    id="${ID:-}"
    like="${ID_LIKE:-}"
  fi

  case " $id $like " in
    *debian* | *ubuntu*) echo "apt" ;;
    *arch*) echo "pacman" ;;
    *fedora*) echo "dnf" ;;
    *) return 1 ;;
  esac
}

install_package_list() {
  local distro="$1"
  shift
  (($# > 0)) || return 0

  case "$distro" in
    apt)
      run "${SUDO[@]}" apt-get update
      run "${SUDO[@]}" env DEBIAN_FRONTEND=noninteractive apt-get install -y "$@"
      ;;
    pacman)
      run "${SUDO[@]}" pacman -Sy --needed --noconfirm "$@"
      ;;
    dnf)
      run "${SUDO[@]}" dnf install -y "$@"
      ;;
    *)
      die "Gerenciador de pacotes não suportado: $distro"
      ;;
  esac
}

# Instala o Neovim a partir da release mais recente do GitHub (Ubuntu/Debian).
install_neovim_github() {
  local arch
  case "$(uname -m)" in
    x86_64) arch="x86_64" ;;
    aarch64 | arm64) arch="arm64" ;;
    *) die "Arquitetura não suportada para o Neovim: $(uname -m)" ;;
  esac

  local url="https://github.com/neovim/neovim/releases/latest/download/nvim-linux-${arch}.tar.gz"
  local install_dir="/opt/nvim-linux-${arch}"

  if [[ "$DRY_RUN" == true ]]; then
    info "[DRY-RUN] baixaria $url e instalaria em $install_dir"
    return 0
  fi

  command -v curl >/dev/null 2>&1 || die "curl é necessário para baixar o Neovim."

  local tmpdir
  tmpdir="$(mktemp -d)"
  TEMP_DIRS+=("$tmpdir")

  info "Baixando Neovim ($arch)..."
  run curl -fsSL "$url" -o "$tmpdir/nvim.tar.gz"
  run "${SUDO[@]}" rm -rf -- "$install_dir"
  run "${SUDO[@]}" tar -C /opt -xzf "$tmpdir/nvim.tar.gz"

  if [[ ":$PATH:" != *":$install_dir/bin:"* ]]; then
    warn "Adicione $install_dir/bin ao PATH para usar o Neovim."
  fi
}

install_required_packages() {
  local distro
  distro="$(detect_distro)" || die "Distribuição não suportada. Suportadas: Ubuntu/Debian, Arch e Fedora."

  info "Distribuição detectada: $distro"

  if [[ "$distro" == "apt" ]]; then
    info "Instalando pacotes: tmux"
    install_package_list "$distro" tmux
    install_neovim_github
  else
    info "Instalando pacotes: neovim tmux"
    install_package_list "$distro" neovim tmux
  fi
}

# Verifica se o git está disponível; não tenta instalá-lo.
require_git() {
  if command -v git >/dev/null 2>&1; then
    debug "git já está instalado."
    return 0
  fi
  return 1
}

# -----------------------------------------------------------------------------
# Backup e instalação dos dotfiles
# -----------------------------------------------------------------------------
# Renomeia o destino para "<destino>.bak". Se o .bak já existir, usa
# "<destino>.bak.<timestamp>" (e um sufixo numérico em caso de colisão).
backup_path() {
  local target="$1"
  if [[ ! -e "$target" && ! -L "$target" ]]; then
    return 0
  fi

  local backup="${target}.bak"
  if [[ -e "$backup" || -L "$backup" ]]; then
    local stamp
    stamp="$(date +%Y%m%d-%H%M%S)"
    backup="${target}.bak.${stamp}"
    local n=1
    while [[ -e "$backup" || -L "$backup" ]]; do
      backup="${target}.bak.${stamp}.${n}"
      n=$((n + 1))
    done
  fi

  info "Backup: $target -> $backup"
  run mv -- "$target" "$backup"
}

ensure_dir() {
  local dir="$1"
  [[ -d "$dir" ]] && return 0
  run mkdir -p -- "$dir"
}

install_dotfiles() {
  local repo_dir="$1"
  local nvim_src="$repo_dir/nvim"
  local tmux_src="$repo_dir/tmux/tmux.conf"

  [[ -d "$nvim_src" ]] || die "Diretório não encontrado: $nvim_src"
  [[ -f "$tmux_src" ]] || die "Arquivo não encontrado: $tmux_src"

  local nvim_dest="$HOME/.config/nvim"
  local tmux_dest="$HOME/.tmux.conf"

  ensure_dir "$(dirname -- "$nvim_dest")"
  backup_path "$nvim_dest"
  info "Instalando Neovim: $nvim_src -> $nvim_dest"
  run cp -a -- "$nvim_src" "$nvim_dest"

  backup_path "$tmux_dest"
  info "Instalando tmux: $tmux_src -> $tmux_dest"
  run cp -a -- "$tmux_src" "$tmux_dest"
}

# Clona o TPM (gerenciador de plugins usado pelo tmux.conf) quando necessário.
install_tpm() {
  local tpm_dir="$HOME/.tmux/plugins/tpm"

  if [[ -d "$tpm_dir/.git" ]]; then
    debug "TPM já está instalado em $tpm_dir."
    return 0
  fi
  if [[ -e "$tpm_dir" ]]; then
    warn "Já existe $tpm_dir, mas não é um clone do TPM; pulando."
    return 0
  fi

  if ! require_git; then
    die "git não encontrado. O git é necessário para instalar o TPM; instale-o e execute novamente."
  fi

  ensure_dir "$(dirname -- "$tpm_dir")"
  info "Instalando TPM em $tpm_dir"
  run git clone --depth 1 https://github.com/tmux-plugins/tpm "$tpm_dir"
  info "Depois de abrir o tmux, pressione prefixo + I para instalar os plugins."
}

# -----------------------------------------------------------------------------
# WSL: win32yank para integração com o clipboard do Windows
# -----------------------------------------------------------------------------
is_wsl() {
  [[ -n "${WSL_DISTRO_NAME:-}" ]] && return 0
  [[ -r /proc/version ]] && grep -qiE '(microsoft|wsl)' /proc/version
}

install_win32yank() {
  if ! is_wsl; then
    debug "Linux nativo detectado; win32yank não é necessário."
    return 0
  fi

  local dest="$HOME/.local/bin/win32yank.exe"
  if [[ -x "$dest" ]]; then
    debug "win32yank já está instalado em $dest."
    return 0
  fi

  local url="https://github.com/equalsraf/win32yank/releases/download/${WIN32YANK_VERSION}/win32yank-x64.zip"

  if [[ "$DRY_RUN" == true ]]; then
    info "[DRY-RUN] baixaria $url e instalaria em $dest"
    return 0
  fi

  command -v curl >/dev/null 2>&1 || die "curl é necessário para baixar o win32yank."
  command -v unzip >/dev/null 2>&1 || die "unzip é necessário para extrair o win32yank."

  local tmpdir
  tmpdir="$(mktemp -d)"
  TEMP_DIRS+=("$tmpdir")

  info "Baixando win32yank ($WIN32YANK_VERSION)..."
  run curl -fsSL "$url" -o "$tmpdir/win32yank.zip"
  run unzip -o -q "$tmpdir/win32yank.zip" -d "$tmpdir"

  ensure_dir "$(dirname -- "$dest")"
  backup_path "$dest"
  info "Instalando win32yank: $dest"
  run install -m 0755 "$tmpdir/win32yank.exe" "$dest"
}

# -----------------------------------------------------------------------------
# Modos de execução
# -----------------------------------------------------------------------------
is_local_checkout() {
  [[ -n "$SCRIPT_DIR" ]] || return 1
  [[ -d "$SCRIPT_DIR/nvim" && -d "$SCRIPT_DIR/tmux" ]]
}

run_setup() {
  local repo_dir="$1"

  info "Diretório dos dotfiles: $repo_dir"
  install_required_packages
  install_dotfiles "$repo_dir"
  install_tpm
  install_win32yank

  if [[ "$DOTFILES_REMOTE_INSTALL" == "true" ]]; then
    info "Instalação remota concluída. O clone temporário será removido."
  else
    info "Instalação concluída."
  fi
}

# Executa o setup a partir de um clone temporário (quando chamado via curl).
remote_bootstrap() {
  if ! require_git; then
    error "git não encontrado. A instalação remota via curl requer o git; instale-o e execute novamente."
    return 1
  fi

  info "Execução remota detectada. Clonando $REPO_URL (branch: $REPO_BRANCH)..."

  local tmpdir clone_dir
  tmpdir="$(mktemp -d)"
  TEMP_DIRS+=("$tmpdir")
  clone_dir="$tmpdir/dotfiles"

  run git clone --depth 1 --branch "$REPO_BRANCH" "$REPO_URL" "$clone_dir"

  if [[ "$DRY_RUN" == true ]]; then
    info "[DRY-RUN] executaria: DOTFILES_REMOTE_INSTALL=true bash \"$clone_dir/setup.sh\" $*"
    return 0
  fi

  [[ -f "$clone_dir/setup.sh" ]] || die "setup.sh não encontrado no clone."

  info "Executando setup.sh do clone temporário..."
  DOTFILES_REMOTE_INSTALL=true bash "$clone_dir/setup.sh" "$@"
}

main() {
  parse_args "$@"
  setup_sudo

  if is_local_checkout; then
    if [[ "$DOTFILES_REMOTE_INSTALL" == "true" ]]; then
      info "Execução remota (clone temporário): $SCRIPT_DIR"
    else
      DOTFILES_REMOTE_INSTALL=false
      info "Execução local: $SCRIPT_DIR"
    fi
    run_setup "$SCRIPT_DIR"
  else
    DOTFILES_REMOTE_INSTALL=true
    remote_bootstrap "$@" || exit 1
  fi
}

main "$@"
