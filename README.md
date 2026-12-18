# dotfiles

Configurações pessoais de **Neovim** e **tmux**, instaladas por um script único (`setup.sh`).

- **Neovim**: baseado no [kickstart.nvim](https://github.com/nvim-lua/kickstart.nvim), com plugins gerenciados pelo `vim.pack` (nativo do Neovim 0.12+), LSP via Mason, Treesitter, Telescope, formatação com `conform.nvim` e suporte a JavaScript/TypeScript, Vue, Angular e Edge.
- **tmux**: prefixo `Ctrl+Space`, navegação com `hjkl`, plugins via [TPM](https://github.com/tmux-plugins/tpm) e integração de clipboard com WSL, Wayland e X11.

## Estrutura

```
.
├── nvim/               # Configuração do Neovim (~/.config/nvim)
├── tmux/tmux.conf      # Configuração do tmux (~/.tmux.conf)
├── setup.sh            # Script de instalação
├── Dockerfile.ubuntu   # Ambientes de teste (Ubuntu/Debian)
├── Dockerfile.arch     # Ambientes de teste (Arch Linux)
└── Dockerfile.fedora   # Ambientes de teste (Fedora)
```

## Pré-requisitos

O `setup.sh` instala **apenas** o Neovim, o tmux e os dotfiles. Todo o restante precisa já estar disponível no sistema.

### Obrigatórios

| Dependência | Para que serve |
| --- | --- |
| `git` | Clonar o repositório no modo remoto e instalar o TPM. Também usado pelo `gitsigns.nvim`. |
| `curl` | Baixar o Neovim no Ubuntu/Debian, o `win32yank` no WSL e pacotes do Mason. |
| `unzip` | Extrair `win32yank` e pacotes do Mason. |
| `make` e `gcc` | Compilar `telescope-fzf-native.nvim`, o `jsregexp` do LuaSnip e os parsers do Treesitter. |
| `tree-sitter-cli` | Compilar/instalar parsers pelo `nvim-treesitter` (branch `main`). |
| `node` e `npm` | Instalar os servidores LSP de JS/TS, Vue, Angular, Emmet e o `edge-language-server` (via Mason/npm), além de `prettier` e `js-debug-adapter`. |
| `ripgrep` (`rg`) | Busca de texto do Telescope (`<leader>sg`, `<leader>sw`). |
| `fd-find` (`fd`) | Busca de arquivos do Telescope (`<leader>sf`). |
| `tar` | Extrair o tarball do Neovim no Ubuntu/Debian (já vem na base do sistema). |
| `sudo` (ou rodar como root) | Instalar pacotes e escrever em `/opt`. |

> **Neovim 0.12 ou superior** é necessário (`vim.pack`). No Ubuntu/Debian o script instala a release mais recente do GitHub. No Arch e no Fedora ele usa o pacote da distribuição — verifique com `nvim --version` se a versão atende ao requisito.

### Opcionais

| Dependência | Para que serve |
| --- | --- |
| `wl-clipboard` (`wl-copy`/`wl-paste`) | Clipboard no Wayland. |
| `xclip` ou `xsel` | Clipboard no X11. |
| Nerd Font | Ícones na interface (ative com `vim.g.have_nerd_font = true` em `nvim/init.lua`). |

### Instalação por distribuição

```bash
# Ubuntu/Debian
sudo apt install git curl unzip make gcc nodejs npm ripgrep fd-find

# Arch Linux
sudo pacman -S git curl unzip make gcc nodejs npm ripgrep fd tree-sitter-cli

# Fedora
sudo dnf install git curl unzip make gcc nodejs npm ripgrep fd-find
```

`tree-sitter-cli` costuma não estar nos repositórios do Ubuntu/Debian e do Fedora. Alternativas:

```bash
cargo install tree-sitter-cli          # via Rust
npm install -g tree-sitter-cli         # via npm
# ou baixe o binário em https://github.com/tree-sitter/tree-sitter/releases
```

No Ubuntu/Debian o pacote `fd-find` instala o binário como `fdfind`. Crie um link para o Telescope encontrá-lo:

```bash
mkdir -p ~/.local/bin && ln -sf "$(command -v fdfind)" ~/.local/bin/fd
```

## Uso

### Execução local (repositório clonado)

```bash
git clone https://github.com/AnndreJunior/dotfiles.git
cd dotfiles
chmod +x setup.sh
./setup.sh
```

### Execução remota (via `curl`)

Requer `git` instalado.

```bash
curl -fsSL https://raw.githubusercontent.com/AnndreJunior/dotfiles/main/setup.sh \
  | bash -s -- [--debug] [--dry-run]
```

O script clona o repositório em um diretório temporário, executa a instalação e remove o clone ao final.

### Opções

| Opção | Descrição |
| --- | --- |
| `--debug` | Exibe informações detalhadas da execução (comandos executados, decisões). |
| `--dry-run` | Mostra o que seria feito, sem alterar nada no sistema. |
| `-h`, `--help` | Exibe a ajuda. |

Recomenda-se rodar primeiro em modo simulação:

```bash
./setup.sh --dry-run --debug
```

### Variáveis de ambiente

| Variável | Padrão | Descrição |
| --- | --- | --- |
| `DOTFILES_REPO_URL` | `https://github.com/AnndreJunior/dotfiles.git` | Repositório usado no modo remoto. |
| `DOTFILES_BRANCH` | `main` | Branch clonada no modo remoto. |
| `WIN32YANK_VERSION` | `v0.1.1` | Versão do `win32yank` instalada no WSL. |

Exemplo:

```bash
DOTFILES_BRANCH=dev ./setup.sh
```

## O que o script faz

1. Detecta a distribuição (Ubuntu/Debian, Arch Linux ou Fedora).
2. Instala o **tmux** e o **Neovim**:
   - Ubuntu/Debian: `tmux` via `apt` e Neovim a partir da release mais recente do GitHub, em `/opt/nvim-linux-<arch>`;
   - Arch/Fedora: ambos pelo gerenciador de pacotes.
3. Faz **backup** de configurações existentes antes de sobrescrever.
4. Copia `nvim/` para `~/.config/nvim` e `tmux/tmux.conf` para `~/.tmux.conf`.
5. Instala o **TPM** em `~/.tmux/plugins/tpm` (se ainda não existir).
6. No **WSL**, baixa o `win32yank.exe` para `~/.local/bin/win32yank.exe` (integração com o clipboard do Windows). Em Linux nativo essa etapa é ignorada.

### Backups

Arquivos existentes nunca são apagados sem backup. O destino é renomeado para `<caminho>.bak`; se esse nome já existir, usa-se `<caminho>.bak.<timestamp>` (com sufixo numérico em caso de colisão). Exemplos:

```
~/.config/nvim      -> ~/.config/nvim.bak
~/.tmux.conf        -> ~/.tmux.conf.bak
~/.tmux.conf.bak    -> ~/.tmux.conf.bak.20260101-120000
```

## Pós-instalação

1. **PATH do Neovim (Ubuntu/Debian):** adicione `/opt/nvim-linux-x86_64/bin` (ou `arm64`) ao `PATH`:
   ```bash
   echo 'export PATH="/opt/nvim-linux-x86_64/bin:$PATH"' >> ~/.bashrc
   ```
2. **tmux:** abra o tmux e pressione `Ctrl+Space` seguido de `I` para instalar os plugins.
3. **Neovim:** abra o `nvim`; os plugins são instalados automaticamente pelo `vim.pack`, e o Mason instala os servidores LSP/formatadores. Verifique o ambiente com `:checkhealth`.
4. **Clipboard:**
   - WSL: usa `~/.local/bin/win32yank.exe`;
   - Wayland: requer `wl-clipboard`;
   - X11: requer `xclip` ou `xsel`.

## Ambientes de teste (Docker)

Os `Dockerfile.*` apenas copiam o repositório para `/dotfiles` na imagem correspondente, servindo para validar o `setup.sh` em cada distribuição:

```bash
docker build -f Dockerfile.ubuntu -t dotfiles-ubuntu .
docker run --rm -it dotfiles-ubuntu bash
# dentro do container:
#   ./setup.sh --dry-run --debug
```

## Solução de problemas

- **"Distribuição não suportada"**: apenas Ubuntu/Debian, Arch Linux e Fedora são suportados.
- **"git não encontrado"**: instale o `git` (necessário no modo remoto e para o TPM).
- **`nvim` não encontrado após a instalação**: ajuste o `PATH` conforme a seção de pós-instalação.
- **Telescope não encontra arquivos**: verifique se `fd` (ou `fdfind`) e `rg` estão no `PATH`.
- **Parsers do Treesitter falham**: confirme `tree-sitter-cli`, `gcc` e `make` instalados.
- **LSP de JS/TS não funciona**: confirme `node` e `npm` no `PATH` e rode `:Mason` para ver o status.
