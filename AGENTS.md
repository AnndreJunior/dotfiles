# AGENTS.md

Este repositório contém meus dotfiles pessoais. Novas configurações serão adicionadas ao projeto ao longo do tempo (como zsh e outras).

## Estrutura

- Configurações (dotfiles) do projeto, que serão adicionadas ao longo do tempo
- `setup.sh` — script de instalação (a ser criado)
- `packages.txt` — lista de pacotes Linux necessários

## Sobre o `setup.sh`

Haverá um script chamado `setup.sh` na raiz do repositório, responsável por:

- Instalar os pacotes necessários para o sistema.
- Instalar/copiar os dotfiles do projeto para os locais corretos.

### Requisitos do script

- **Backup obrigatório**: sempre fazer backup de qualquer configuração já existente antes de sobrescrevê-la. Nunca apague ou substitua uma config existente sem backup prévio.
- **Modo debug**: deve aceitar a flag `--debug` para exibir informações detalhadas da execução.
- **Modo simulação**: deve aceitar a flag `--dry-run` para mostrar o que seria feito sem alterar nada no sistema.
- **Distribuições suportadas**: Ubuntu/Debian, Arch Linux e Fedora.

### Pacotes e dependências

- Os pacotes Linux necessários estão listados no arquivo `packages.txt`. O `setup.sh` deve consultar essa lista e instalá-los conforme a distribuição.
- **WSL**: a configuração do Neovim usa `~/.local/bin/win32yank.exe` para acessar o clipboard do Windows. No WSL, o `setup.sh` deve baixar/instalar o `win32yank.exe` nesse caminho (com permissão de execução). Em Linux nativo, esse binário não é necessário.

## Diretrizes para agentes

- **Commits**: só devem ser feitos após revisão prévia das alterações. Não commite mudanças sem que elas tenham sido revisadas e aprovadas.
- Preserve o estilo e a estrutura existentes dos arquivos de configuração.
- Ao alterar configurações, mantenha a compatibilidade com WSL, Wayland e X11 sempre que possível.
