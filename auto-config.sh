#!/bin/bash

# Autor: Nelio Júnior
# Data: 09/05/2026
# Descrição: Script de configuração automática pós-instalação do Arch Linux.
# Versão: 3.0

# Descomentar se quiser ativar para o script parar caso aconteca algum erro.
#set -euo pipefail

# =========================
# Utilitários
# =========================

# Registra data e hora da primeira execução (para saber quando o sistema foi
# configurado). Se o arquivo já existe, não faz nada. Para consultar:
#   cat ~/.config/configuracao-arch-linux/data-instalacao
register_install_date() {
    local dir="$HOME/.config/configuracao-arch-linux"
    local file="$dir/data-instalacao"

    if [[ -f "$file" ]]; then
        echo "Instalação já registrada em: $(cat "$file")"
        return
    fi

    mkdir -p "$dir"
    date '+%d/%m/%Y %H:%M:%S' > "$file"

    echo "Data da instalação registrada: $(cat "$file")"
}

ask_yes_no() {
    local prompt="$1"
    local default="${2:-S}"
    local resposta

    if [[ "$default" == "S" ]]; then
        read -rp "$prompt [S/n]: " resposta
        resposta="${resposta:-S}"
    else
        read -rp "$prompt [s/N]: " resposta
        resposta="${resposta:-N}"
    fi

    resposta="$(echo "$resposta" | tr '[:lower:]' '[:upper:]')"

    [[ "$resposta" == "S" ]]
}

check_not_root() {
    if [[ "$EUID" -eq 0 ]]; then
        echo "Por favor, não execute este script como root."
        echo "Execute como usuário normal com sudo configurado."
        exit 1
    fi
}

check_sudo() {
    echo "Verificando sudo..."
    sudo -v
}

safe_source_file() {
    local file="$1"

    if [[ -f "$file" ]]; then
        # shellcheck disable=SC1090
        source "$file"
    fi
}

# =========================
# Pacman / Sistema
# =========================

configure_pacman() {
    echo "Configurando pacman..."

    sudo sed -i 's/^#Color/Color/' /etc/pacman.conf

    if grep -q '^#ParallelDownloads' /etc/pacman.conf; then
        sudo sed -i 's/^#ParallelDownloads.*/ParallelDownloads = 10/' /etc/pacman.conf
    elif grep -q '^ParallelDownloads' /etc/pacman.conf; then
        sudo sed -i 's/^ParallelDownloads.*/ParallelDownloads = 10/' /etc/pacman.conf
    else
        echo 'ParallelDownloads = 10' | sudo tee -a /etc/pacman.conf > /dev/null
    fi
}

enable_multilib() {
    echo "Ativando repositório multilib..."

    if grep -q '^\[multilib\]' /etc/pacman.conf; then
        echo "Multilib já está ativo."
        return
    fi

    sudo sed -i '/^#\[multilib\]/,/^#Include = \/etc\/pacman.d\/mirrorlist/ s/^#//' /etc/pacman.conf
}

update_system() {
    echo "Atualizando sistema..."
    sudo pacman -Syu --noconfirm
}

prism_launcher_instances_sync() {
    echo "Configurando sincronização das instâncias do Prism Launcher..."

    local prism_source="$HOME/Documentos/Jogos/Minecraft/PrismLauncher/instances"
    local prism_destination="$HOME/.local/share/PrismLauncher/instances"
    local prism_destination_parent

    prism_destination_parent="$(dirname "$prism_destination")"

    # Cria a pasta sincronizada e a pasta-pai usada pelo Prism Launcher.
    mkdir -p "$prism_source"
    mkdir -p "$prism_destination_parent"

    # Não altera nada se o destino já for um link para a origem correta.
    if [[ -L "$prism_destination" ]]; then
        if [[ "$(readlink -f -- "$prism_destination")" == "$(readlink -f -- "$prism_source")" ]]; then
            echo "O link das instâncias do Prism Launcher já está configurado corretamente."
            return
        fi
    fi

    # Preserva qualquer arquivo, pasta ou link incorreto que já exista no destino.
    if [[ -e "$prism_destination" || -L "$prism_destination" ]]; then
        local backup_path="${prism_destination}.backup-$(date +%Y%m%d-%H%M%S)"

        echo "O destino atual será preservado em:"
        echo "$backup_path"
        mv -- "$prism_destination" "$backup_path"
    fi

    ln -s -- "$prism_source" "$prism_destination"

    echo "Link simbólico criado:"
    echo "$prism_destination -> $prism_source"
}

install_packages() {
    echo "Instalando pacotes principais..."

    sudo pacman -S --needed --noconfirm \
        base-devel \
        git \
        curl \
        wget \
        zsh \
        firejail \
        nvm \
        rustup \
        steam \
        mangohud \
        openrgb \
        filezilla \
        discord \
        cups \
        cups-filters \
        avahi \
        nss-mdns \
        ghostscript \
        gsfonts \
        dkms \
        linux-headers \
        fastfetch \
        telegram-desktop \
        gimp \
        obs-studio \
        inkscape \
        qbittorrent \
        audacity \
        fuse2 \
        jdk-openjdk \
        vlc \
        vlc-plugins-all \
        yt-dlp \
        github-cli \
        docker \
        docker-compose \
        croc \
        flatpak \
        partitionmanager \
        okular \
        gwenview \
        cmatrix \
        ark \
        proton-vpn-gtk-app \
        kdeconnect \
        libreoffice-still-pt-br

    # O zed depende de nodejs>=18 e npm, mas eles vêm do nvm. O --assume-installed
    # com versão faz o pacman considerar as dependências satisfeitas.
    sudo pacman -S --needed --noconfirm \
        --assume-installed nodejs=99 \
        --assume-installed npm=99 \
        zed
}

install_zen_browser() {
    echo "Instalando Zen Browser..."

    curl -fsSL https://github.com/zen-browser/updates-server/raw/refs/heads/main/install.sh | "$SHELL"
}

# =========================
# DNS
# =========================

configure_systemd_resolved() {
    echo "Configurando systemd-resolved..."

    sudo systemctl enable --now systemd-resolved.service
}

# =========================
# Git / GitHub
# =========================

configure_git_github() {
    if ! ask_yes_no "Deseja configurar o Git e o GitHub?" "S"; then
        echo "Configuração do Git e do GitHub ignorada."
        return
    fi

    local username
    local email

    read -rp "Digite o seu nome de usuário para o Git: " username
    read -rp "Digite o seu e-mail para o Git: " email

    git config --global user.name "$username"
    git config --global user.email "$email"

    echo "Git configurado. Iniciando autenticação no GitHub..."
    gh auth login
}

# =========================
# AB Download Manager
# =========================

install_ab_download_manager() {
    if ask_yes_no "Deseja instalar o AB Download Manager?" "N"; then
        echo "Instalando AB Download Manager..."
        bash <(curl -fsSL https://raw.githubusercontent.com/amir1376/ab-download-manager/master/scripts/install.sh)
    else
        echo "AB Download Manager ignorado."
    fi
}

configure_ab_download_manager() {
    if ! ask_yes_no "Deseja configurar o AB Download Manager?" "S"; then
        echo "Configuração do AB Download Manager ignorada."
        return
    fi

    echo "Configurando o AB Download Manager..."

    local abdm_source="$HOME/Documentos/Backups/Programas/AB Download Manager/config"
    local abdm_destination="$HOME/.abdm/config"
    local abdm_destination_parent

    abdm_destination_parent="$(dirname "$abdm_destination")"

    # Cria a pasta sincronizada e a pasta-pai utilizada pelo AB Download Manager.
    mkdir -p "$abdm_source"
    mkdir -p "$abdm_destination_parent"

    # Não altera nada se o destino já for um link para a origem correta.
    if [[ -L "$abdm_destination" ]]; then
        if [[ "$(readlink -f -- "$abdm_destination")" == "$(readlink -f -- "$abdm_source")" ]]; then
            echo "O link de configuração do AB Download Manager já está configurado corretamente."
            return
        fi
    fi

    # Preserva qualquer arquivo, pasta ou link incorreto existente no destino.
    if [[ -e "$abdm_destination" || -L "$abdm_destination" ]]; then
        local backup_path="${abdm_destination}.backup-$(date +%Y%m%d-%H%M%S)"

        echo "A configuração atual será preservada em:"
        echo "$backup_path"

        mv -- "$abdm_destination" "$backup_path"
    fi

    ln -s -- "$abdm_source" "$abdm_destination"

    echo "Link simbólico criado:"
    echo "$abdm_destination -> $abdm_source"
}

# =========================
# Zed
# =========================

configure_zed() {
    local zed_source="$HOME/Documentos/Backups/Programas/Zed/settings.json"
    local zed_destination="$HOME/.config/zed/settings.json"

    if [[ ! -f "$zed_source" ]]; then
        echo "Arquivo de configuração do Zed não encontrado em:"
        echo "$zed_source"
        echo "Configuração do Zed ignorada."
        return
    fi

    echo "Configurando o Zed..."

    mkdir -p "$(dirname "$zed_destination")"

    # Não altera nada se o destino já for um link para a origem correta.
    if [[ -L "$zed_destination" ]]; then
        if [[ "$(readlink -f -- "$zed_destination")" == "$(readlink -f -- "$zed_source")" ]]; then
            echo "O link de configuração do Zed já está configurado corretamente."
            return
        fi
    fi

    # Preserva qualquer arquivo, pasta ou link incorreto existente no destino.
    if [[ -e "$zed_destination" || -L "$zed_destination" ]]; then
        local backup_path="${zed_destination}.backup-$(date +%Y%m%d-%H%M%S)"

        echo "A configuração atual será preservada em:"
        echo "$backup_path"

        mv -- "$zed_destination" "$backup_path"
    fi

    ln -s -- "$zed_source" "$zed_destination"

    echo "Link simbólico criado:"
    echo "$zed_destination -> $zed_source"
}

# =========================
# OpenRGB
# =========================

configure_openrgb() {
    if ! ask_yes_no "Deseja configurar o OpenRGB?" "S"; then
        echo "Configuração do OpenRGB ignorada."
        return
    fi

    echo "Configurando o OpenRGB..."

    local openrgb_source="$HOME/Documentos/Backups/Programas/OpenRGB"
    local openrgb_destination="$HOME/.config/OpenRGB"
    local item
    local source_path
    local destination_path
    local backup_path

    mkdir -p "$openrgb_destination"

    for item in profiles OpenRGB.json; do
        source_path="$openrgb_source/$item"
        destination_path="$openrgb_destination/$item"

        if [[ ! -e "$source_path" ]]; then
            echo "Origem não encontrada; link não criado:"
            echo "$source_path"
            continue
        fi

        # Não altera nada se o destino já for um link para a origem correta.
        if [[ -L "$destination_path" ]]; then
            if [[ "$(readlink -f -- "$destination_path")" == "$(readlink -f -- "$source_path")" ]]; then
                echo "O link do OpenRGB já está configurado corretamente: $item"
                continue
            fi
        fi

        # Preserva qualquer arquivo, pasta ou link incorreto existente no destino.
        if [[ -e "$destination_path" || -L "$destination_path" ]]; then
            backup_path="${destination_path}.backup-$(date +%Y%m%d-%H%M%S)"

            echo "O destino atual será preservado em:"
            echo "$backup_path"
            mv -- "$destination_path" "$backup_path"
        fi

        ln -s -- "$source_path" "$destination_path"

        echo "Link simbólico criado:"
        echo "$destination_path -> $source_path"
    done
}

# =========================
# Impressora
# =========================

configure_printer() {
    if ! ask_yes_no "Deseja configurar uma impressora agora?" "S"; then
        echo "Configuração de impressora ignorada."
        return
    fi

    echo "Configurando serviço de impressão..."

    sudo systemctl enable --now cups.service
    sudo systemctl enable --now avahi-daemon.service

    echo
    read -rp "Digite o IPv4 da impressora: " printer_ip
    read -rp "Digite o nome para salvar a impressora: " printer_name

    if [[ -z "$printer_ip" || -z "$printer_name" ]]; then
        echo "IP ou nome da impressora vazio. Cancelando configuração da impressora."
        return
    fi

    printer_name="${printer_name// /_}"

    echo
    echo "Adicionando impressora:"
    echo "Nome: $printer_name"
    echo "IP: $printer_ip"
    echo

    sudo lpadmin -p "$printer_name" -E -v "ipp://$printer_ip/ipp/print" -m everywhere
    sudo lpoptions -d "$printer_name"

    echo
    echo "Impressora configurada como padrão."

    if ask_yes_no "Deseja imprimir uma página de teste?" "N"; then
        echo "Teste de impressão Arch Linux" | lp -d "$printer_name"
        echo "Página de teste enviada."
    fi
}

# =========================
# ZSH / Oh My Zsh
# =========================

configure_zsh() {
    if ! ask_yes_no "Deseja configurar ZSH e Oh My Zsh?" "S"; then
        echo "Configuração do ZSH ignorada."
        return
    fi

    install_oh_my_zsh() {
        if [[ -d "$HOME/.oh-my-zsh" ]]; then
            echo "Oh My Zsh já está instalado."
            return
        fi

        echo "Instalando Oh My Zsh..."
        RUNZSH=no CHSH=no KEEP_ZSHRC=yes sh -c "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)"
    }

    install_plugin() {
        local repo_url="$1"
        local target_dir="$2"

        if [[ -d "$target_dir" ]]; then
            echo "Plugin já instalado: $target_dir"
            return
        fi

        git clone "$repo_url" "$target_dir"
    }

    sudo chsh -s /bin/zsh "$USER"

    install_oh_my_zsh

    mkdir -p "$HOME/.oh-my-zsh/custom/plugins"

    install_plugin "https://github.com/zsh-users/zsh-autosuggestions.git" \
        "$HOME/.oh-my-zsh/custom/plugins/zsh-autosuggestions"

    install_plugin "https://github.com/zsh-users/zsh-syntax-highlighting.git" \
        "$HOME/.oh-my-zsh/custom/plugins/zsh-syntax-highlighting"

    if [[ -f "$HOME/.zshrc" ]]; then
        sed -i 's/ZSH_THEME="robbyrussell"/ZSH_THEME="agnoster"/' "$HOME/.zshrc"
        sed -i 's/plugins=(git)/plugins=(git zsh-autosuggestions zsh-syntax-highlighting)/' "$HOME/.zshrc"
    fi

    echo "ZSH configurado para o usuário $USER."
    echo "Faça logout/login para aplicar o shell padrão."
}

# =========================
# Paru / AUR
# =========================

install_paru() {
    if command -v paru > /dev/null 2>&1; then
        echo "Paru já está instalado."
        return
    fi

    echo "Instalando paru..."

    mkdir -p "$HOME/Downloads"

    local build_dir="$HOME/Downloads/paru"

    rm -rf "$build_dir"
    git clone https://aur.archlinux.org/paru.git "$build_dir"

    cd "$build_dir"
    makepkg -si --noconfirm

    cd "$HOME"
    rm -rf "$build_dir"
}

install_aur_packages() {
    if ! command -v paru > /dev/null 2>&1; then
        echo "Paru não encontrado. Pulando pacotes AUR."
        return
    fi

    echo "Instalando pacotes AUR..."

    # Sem --noconfirm: o paru exibe os PKGBUILDs/diffs para o usuário aprovar
    paru -S --needed \
        claude-desktop \
        heroic-games-launcher-bin \
        spotifast-bin
}

# =========================
# Bluetooth
# =========================

configure_bluetooth() {
    if ! ask_yes_no "Deseja ativar o Bluetooth?" "S"; then
        echo "Bluetooth ignorado."
        return
    fi

    echo "Configurando Bluetooth..."

    if [[ -f /etc/bluetooth/main.conf ]]; then
        sudo sed -i 's/^#AutoEnable=.*/AutoEnable=true/' /etc/bluetooth/main.conf
        sudo sed -i 's/^AutoEnable=.*/AutoEnable=true/' /etc/bluetooth/main.conf
    fi

    sudo systemctl enable --now bluetooth.service
}

# =========================
# Xpadneo
# =========================

install_xpadneo() {
    if ! ask_yes_no "Deseja instalar o xpadneo para controle Xbox via Bluetooth?" "N"; then
        echo "xpadneo ignorado."
        return
    fi

    echo "Instalando xpadneo..."

    sudo modprobe uhid || true

    local repo_url="https://github.com/atar-axis/xpadneo.git"
    local target_dir="$HOME/Downloads/xpadneo"

    rm -rf "$target_dir"
    git clone "$repo_url" "$target_dir"

    cd "$target_dir"
    sudo ./install.sh
    sudo modprobe hid-xpadneo || true

    cd "$HOME"
    rm -rf "$target_dir"

    echo "xpadneo instalado."
}

# =========================
# Firewall
# =========================

configure_firewall() {
    if ! ask_yes_no "Deseja ativar o firewall UFW?" "S"; then
        echo "Firewall ignorado."
        return
    fi

    echo "Configurando firewall..."

    sudo systemctl enable --now ufw.service

    sudo ufw default deny incoming
    sudo ufw default allow outgoing

    sudo ufw --force enable

    echo "Firewall UFW ativado."
}

# =========================
# Docker
# =========================

configure_docker() {
    if ! ask_yes_no "Deseja configurar o Docker?" "S"; then
        echo "Docker ignorado."
        return
    fi

    echo "Configurando Docker..."

    sudo systemctl enable --now docker.service
    sudo usermod -aG docker "$USER"

    echo "Docker configurado."
    echo "Faça logout/login para o grupo docker funcionar sem sudo."
}

# =========================
# NVM / Node
# =========================

configure_nvm() {
    if ! ask_yes_no "Deseja configurar NVM e instalar Node.js?" "S"; then
        echo "NVM ignorado."
        return
    fi

    echo "Configurando NVM..."

    if ! grep -q 'init-nvm.sh' "$HOME/.zshrc" 2>/dev/null; then
        {
            echo ''
            echo '# NVM'
            echo 'source /usr/share/nvm/init-nvm.sh'
        } >> "$HOME/.zshrc"
    fi

    safe_source_file /usr/share/nvm/init-nvm.sh

    nvm install node
    nvm use node

    echo "NVM e Node.js configurados."
}

# =========================
# Rustup
# =========================

configure_rustup() {
    echo "Configurando rustup..."

    rustup default stable
}

# =========================
# Claude Code CLI
# =========================

install_claude_code_cli() {
    if ! ask_yes_no "Deseja instalar o Claude Code CLI?" "S"; then
        echo "Claude Code CLI ignorado."
        return
    fi

    echo "Instalando Claude Code CLI..."
    curl -fsSL https://claude.ai/install.sh | bash

    if ! grep -q 'HOME/.local/bin' "$HOME/.zshrc" 2>/dev/null; then
        echo 'export PATH="$HOME/.local/bin:$PATH"' >> "$HOME/.zshrc"
    fi
    export PATH="$HOME/.local/bin:$PATH"

    echo "Claude Code CLI instalado: $(claude --version)"
}

# =========================
# Cronie
# =========================

configure_cronie() {
    echo "Ativando cronie..."
    sudo systemctl enable --now cronie.service
}

# =========================
# MangoHud
# =========================

customize_mangohud() {
    echo "Configurando MangoHud..."

    mkdir -p "$HOME/.config/MangoHud"

    cat > "$HOME/.config/MangoHud/MangoHud.conf" << EOF
no_display
toggle_hud=Shift+F12
gpu_fan=1
gpu_name
gpu_voltage
gpu_mem_clock
gpu_core_clock
gpu_power
cpu_power
cpu_mhz
ram
vram
swap
EOF
}

# Faz todos os jogos da Steam iniciarem com o MangoHud.
# A Steam ainda não foi aberta, então o atalho local não existe: copia o
# steam.desktop do sistema para ~/.local/share/applications (que tem prioridade)
# e adiciona MANGOHUD=1 nas linhas Exec.
configure_steam_mangohud() {
    local system_desktop="/usr/share/applications/steam.desktop"
    local user_desktop="$HOME/.local/share/applications/steam.desktop"

    if [[ ! -f "$system_desktop" ]]; then
        echo "steam.desktop não encontrado. Pulando MangoHud na Steam."
        return
    fi

    echo "Configurando MangoHud na Steam..."

    mkdir -p "$HOME/.local/share/applications"
    cp "$system_desktop" "$user_desktop"

    sed -i 's|^Exec=|Exec=env MANGOHUD=1 |' "$user_desktop"
}

# =========================
# Flatpak
# =========================

configure_flatpak() {
    echo "Configurando Flatpak..."

    flatpak remote-add --if-not-exists flathub https://flathub.org/repo/flathub.flatpakrepo

    if ask_yes_no "Deseja adicionar também o Flathub Beta?" "N"; then
        flatpak remote-add --if-not-exists flathub-beta https://flathub.org/beta-repo/flathub-beta.flatpakrepo
    fi
}

# =========================
# Fstab
# =========================

add_disk_fstab() {
    if ask_yes_no "Deseja adicionar disco ao fstab?" "N"; then
        echo
        sudo blkid
        echo

        read -rp "Digite o nome do disco para comentário, ex: HD Jogos: " disk_comment
        read -rp "Digite o UUID do disco: " uuid
        read -rp "Digite o ponto de montagem, ex: /mnt/jogos: " mount_point
        read -rp "Digite o tipo de sistema de arquivos, ex: ext4, btrfs, ntfs: " fs_type

        if [[ -z "$uuid" || -z "$mount_point" || -z "$fs_type" ]]; then
            echo "Dados incompletos. Cancelando configuração do fstab."
            return
        fi

        sudo mkdir -p "$mount_point"

        echo -e "\n# $disk_comment\nUUID=$uuid $mount_point $fs_type defaults 0 0" | sudo tee -a /etc/fstab > /dev/null

        echo "Entrada adicionada ao /etc/fstab."
    else
        echo "Você escolheu não configurar disco no fstab."
    fi
}

# =========================
# Main
# =========================

main() {
    check_not_root
    check_sudo

    register_install_date

    configure_pacman
    enable_multilib
    update_system
    install_packages
    install_zen_browser

    configure_systemd_resolved

    configure_docker
    configure_flatpak
    customize_mangohud
    configure_steam_mangohud
    prism_launcher_instances_sync

    configure_printer

    install_ab_download_manager
    configure_ab_download_manager
    configure_openrgb
    configure_zed

    configure_zsh
    configure_nvm
    configure_rustup
    install_claude_code_cli

    configure_git_github
    add_disk_fstab

    install_paru
    install_aur_packages

    echo
    echo "Configuração finalizada."
    echo "Recomendo reiniciar o sistema agora."
}

main
