#!/usr/bin/env bash
# =============================================================================
#  Pós-instalação do Linux Mint (Xfce) — ASUS UL30Vt
#  Uso:  bash pos-instalacao-mint.sh        uso comum
#         bash pos-instalacao-mint.sh dev    + ferramentas de desenvolvedor
#         bash pos-instalacao-mint.sh barra [classica|centralizada] [pequenos|grandes]
#                                            só remonta a barra de tarefas
#  (NÃO rode com sudo; ele pede a senha quando precisar)
#  Pode rodar de novo sem medo: o que já estiver feito é só refeito.
# =============================================================================

# ---- Ajuste aqui -------------------------------------------------------------
GIT_NOME="Guilherme"
GIT_EMAIL="16138982+gzmarques@users.noreply.github.com"
TEMPERATURA_FILTRO=4000   # Kelvin. 6500 = sem filtro; 4500 leve; 4000 médio; 3500 forte
INSTALAR_TEMA_FLUENT=1    # 1 = instala e aplica o tema Fluent (visual do Windows 11)
TEMA_COR="dark"           # light (claro), dark (escuro) ou standard (misto)
TEMA_TAMANHO="compact"    # compact (mais justo) ou standard
ICONES="Win11-dark"       # Win11 ou Win11-dark (ícones do Windows 11)
                          # ou Fluent, Fluent-light, Fluent-dark
FONTE="Inter Thin 10"               # interface. Mais legível: "Inter Light 10" ou "Inter 10"
FONTE_TITULO="Inter Medium 10"      # título das janelas
INSTALAR_CHROME=1         # 1 = Google Chrome
INSTALAR_TEAMVIEWER=1     # 1 = TeamViewer
MODO_DEV=0                # 1 = sempre instala as ferramentas de dev (ou rode com "dev")
                          #     Claude Desktop, VS Code, GitHub CLI, compiladores, Python...
INSTALAR_NAPS2=1          # 1 = NAPS2 (digitalizar direto para PDF)
CONFIGURAR_IMPRESSORA=1   # 1 = procura a HP na rede/USB e deixa como padrão (deixe-a ligada)
APAGAR_TELA_MIN=15        # na tomada, a tela apaga após X min, SEM pedir senha (0 = nunca)
LIGAR_FIREWALL=1          # 1 = liga o firewall (bloqueia conexões de fora; o resto segue normal)

# Barra de tarefas no estilo Windows 11 (ícones no meio, menu Iniciar com
# pesquisa e grade de fixados, relógio em duas linhas no canto):
BARRA_WIN11=1             # 1 = monta a barra (e remonta se o estilo abaixo mudar)
                          # 2 = remonta sempre (a barra atual vai para um backup)
                          # 0 = não mexe na barra
ESTILO_BARRA="classica"   # classica: ícones à esquerda, cada janela com o nome
                          #   ao lado (Windows 11 com "Combinar botões: Nunca")
                          # centralizada: ícones no meio, só ícones (padrão do Win11)
ICONES_BARRA="pequenos"   # pequenos (barra de 30 px) ou grandes (48 px)
# Para trocar só a barra, sem rodar o resto:
#   bash pos-instalacao-mint.sh barra centralizada grandes
# Programas fixados na barra e no menu Iniciar, na ordem. Os que não estiverem
# instalados são ignorados. Nome = arquivo em /usr/share/applications sem o .desktop
FIXADOS=(firefox google-chrome thunar libreoffice-writer)

# Se preferir uma barra montada à mão: salve com
#   xfce4-panel-profiles save ~/painel-win11.tar.bz2
# e guarde esse arquivo junto com este script. Se ele estiver na mesma pasta,
# o script restaura essa barra em vez de montar a automática.
PAINEL_SALVO="$(dirname "$(readlink -f "$0")")/painel-win11.tar.bz2"
# Se o painel não estiver ao lado do script, ele tenta baixar deste repositório:
REPO_RAW="https://raw.githubusercontent.com/gzmarques/mint-setup/main"
# -----------------------------------------------------------------------------

set -e
if [ "$EUID" -eq 0 ]; then
  echo "Rode sem sudo: bash $0"; exit 1
fi
case "${1:-}" in
  dev) MODO_DEV=1 ;;
  barra)
    # Só a barra de tarefas: lê as funções do passo 12 e sai
    for a in "${@:2}"; do
      case "$a" in
        classica|clássica|classico|clássico) ESTILO_BARRA=classica ;;
        centralizada|centro|central)          ESTILO_BARRA=centralizada ;;
        pequenos|pequeno|grandes|grande)      ICONES_BARRA="${a%s}s" ;;
        *) echo "Opção desconhecida: $a   (use: classica, centralizada, pequenos ou grandes)"; exit 1 ;;
      esac
    done
    # shellcheck source=/dev/null
    source <(sed -n '/^# >>> BARRA/,/^# <<< BARRA/p' "$0")
    montar_barra_win11
    exit 0 ;;
  "")  ;;
  *)   echo "Opção desconhecida: $1   (use: bash $0,  bash $0 dev  ou  bash $0 barra)"; exit 1 ;;
esac
if [ "$MODO_DEV" = "1" ]; then
  echo -e "\e[1;35mModo desenvolvedor: LIGADO\e[0m"
else
  echo -e "\e[0;90mModo desenvolvedor: desligado  (para ligar: bash $0 dev)\e[0m"
fi

# ---- Barra de progresso fixa no rodapé do terminal ---------------------------
# O texto rola na parte de cima; a última linha fica reservada para a barra.
TOTAL=$(grep -cE '^[[:space:]]*passo "' "$0")   # pular só substitui um passo desligado
ETAPA=0
ETAPA_NOME="Começando"
TEM_TELA=0; [ -t 1 ] && command -v tput >/dev/null && TEM_TELA=1

barra_reservar() {        # separa a última linha só para a barra
  [ "$TEM_TELA" = 1 ] || return 0
  local l; l=$(tput lines)
  printf '\n\e7\e[1;%dr\e8\e[1A' $((l - 1))
}

barra_desenhar() {
  [ "$TEM_TELA" = 1 ] || return 0
  local l c pct larg cheio vazio tempo nome barra_c barra_v
  l=$(tput lines); c=$(tput cols)
  pct=$(( TOTAL > 1 ? (ETAPA - 1) * 100 / (TOTAL - 1) : 100 ))
  [ $pct -lt 0 ] && pct=0
  larg=$(( c / 3 )); [ $larg -lt 10 ] && larg=10
  cheio=$(( larg * pct / 100 )); vazio=$(( larg - cheio ))
  barra_c=$(printf '%*s' $cheio ''); barra_c=${barra_c// /█}
  barra_v=$(printf '%*s' $vazio ''); barra_v=${barra_v// /░}
  tempo=$(printf '%02d:%02d' $((SECONDS / 60)) $((SECONDS % 60)))
  nome="$ETAPA_NOME"
  local sobra=$(( c - larg - 22 ))
  [ $sobra -lt 5 ] && sobra=5
  nome=${nome:0:$sobra}
  printf '\e7\e[1;%dr\e[%d;1H\e[2K' $((l - 1)) "$l"
  printf '\e[1;32m %s\e[0;90m%s\e[0m %3d%%  \e[90m%s\e[0m  %s' \
    "$barra_c" "$barra_v" "$pct" "$tempo" "$nome"
  printf '\e8'
}

barra_soltar() {          # devolve o terminal ao normal
  [ "$TEM_TELA" = 1 ] || return 0
  local l; l=$(tput lines)
  printf '\e7\e[r\e[%d;1H\e[2K\e8' "$l"
}

passo() {
  ETAPA=$((ETAPA + 1)); ETAPA_NOME="$1"
  echo -e "\n\e[1;36m==> $1\e[0m"
  barra_desenhar
}
# Etapa que não precisa rodar (desligada no topo ou já feita): conta na barra e segue
pular() {
  ETAPA=$((ETAPA + 1))
  [ -n "$1" ] && echo -e "\n\e[0;90m--  $1\e[0m"
  barra_desenhar
}
instalado() { dpkg-query -W -f='${Status}' "$1" 2>/dev/null | grep -q "install ok installed"; }

ao_sair() {
  local codigo=$?
  barra_soltar
  local tempo; tempo=$(printf '%02d:%02d' $((SECONDS / 60)) $((SECONDS % 60)))
  if [ $codigo -eq 0 ]; then
    echo -e "\n\e[1;32m████████████ 100%  Concluído em $tempo\e[0m"
  else
    echo -e "\n\e[1;31m✖ Parou na etapa \"$ETAPA_NOME\" (erro $codigo, após $tempo).\e[0m"
    echo "  Me mande as últimas linhas acima. Pode rodar de novo depois de corrigir."
  fi
}
trap ao_sair EXIT
trap 'barra_reservar; barra_desenhar' WINCH   # redesenha se a janela mudar de tamanho

# O apt tem a barra própria dele, que brigaria com a nossa: desligo a dele
# (/usr/bin/apt é o apt original; o "apt" do Mint é um atalho que não aceita -o)
aptq() { sudo /usr/bin/apt -o Dpkg::Progress-Fancy=0 "$@"; }

# Pede a senha uma vez e mantém o sudo vivo até o fim (o script é demorado)
sudo -v
( while kill -0 $$ 2>/dev/null; do sudo -n true; sleep 50; done ) 2>/dev/null &

barra_reservar
barra_desenhar

# 1. Sistema em dia ------------------------------------------------------------
passo "Atualizando o sistema"
aptq update
aptq full-upgrade -y

# 2. Programas ---------------------------------------------------------------
passo "Instalando programas"
PACOTES=(
  git curl wget htop btop neofetch tree ncdu file-roller
  zip unzip p7zip-full unrar xclip libreoffice libreoffice-l10n-pt-br
  libreoffice-help-pt-br fonts-crosextra-carlito fonts-crosextra-caladea
  hplip ipp-usb sane-airscan simple-scan ufw xfce4-clipman lm-sensors
  mesa-utils redshift zram-tools gnupg gnome-keyring sassc
  fonts-noto-core fonts-noto-extra fonts-inter xfce4-panel-profiles
)
if [ "$BARRA_WIN11" != "0" ]; then
  PACOTES+=(xfce4-whiskermenu-plugin)   # menu Iniciar
fi
faltando=()
for p in "${PACOTES[@]}"; do instalado "$p" || faltando+=("$p"); done
if [ ${#faltando[@]} -gt 0 ]; then
  echo "Faltam ${#faltando[@]} de ${#PACOTES[@]}: ${faltando[*]}"
  aptq install -y "${faltando[@]}"
else
  echo "Os ${#PACOTES[@]} programas já estão instalados."
fi

# Dock (faz o papel da barra de tarefas do Windows 11). Ele não existe no
# repositório do Ubuntu 24.04, que é a base do Mint 22: vem do PPA oficial da
# equipe do Xubuntu. A trava em preferences.d faz esse PPA fornecer SÓ o dock,
# nada mais do sistema é trocado por ele. Se der errado, o script não para:
# a barra é montada com os botões de janela que já vêm no Xfce.
if [ "$BARRA_WIN11" != "0" ] && ! instalado xfce4-docklike-plugin; then
  if ! apt-cache show xfce4-docklike-plugin >/dev/null 2>&1; then
    echo "O dock não está nos repositórios do Mint; adicionando o PPA do Xubuntu (só para ele)..."
    sudo tee /etc/apt/preferences.d/xubuntu-extras-so-dock >/dev/null <<'EOF'
# PPA xubuntu-dev/extras: usado só para o xfce4-docklike-plugin
Package: *
Pin: release o=LP-PPA-xubuntu-dev-extras
Pin-Priority: 1

Package: xfce4-docklike-plugin
Pin: release o=LP-PPA-xubuntu-dev-extras
Pin-Priority: 500
EOF
    sudo add-apt-repository -y ppa:xubuntu-dev/extras || true
    aptq update || true
  fi
  aptq install -y xfce4-docklike-plugin \
    || echo "!! Não consegui instalar o dock. A barra vai usar os botões de janela do Xfce."
fi

# 2b. Ferramentas de desenvolvedor (só no modo dev) ------------------------------
if [ "$MODO_DEV" = "1" ]; then
  passo "Ferramentas de desenvolvedor"
  PACOTES_DEV=(build-essential gh python3-venv python3-pip jq sqlite3 shellcheck)
  faltando=()
  for p in "${PACOTES_DEV[@]}"; do instalado "$p" || faltando+=("$p"); done
  if [ ${#faltando[@]} -gt 0 ]; then
    aptq install -y "${faltando[@]}"
  else
    echo "Já estão todas instaladas."
  fi
else
  pular "Ferramentas de desenvolvedor: modo dev desligado"
fi

# 3. zram: swap comprimida na RAM (menos escrita no SSD, mais fôlego) -----------
passo "Configurando zram"
sudo sed -i 's/^#\?ALGO=.*/ALGO=zstd/; s/^#\?PERCENT=.*/PERCENT=50/' /etc/default/zramswap
sudo systemctl enable --now zramswap.service
sudo systemctl restart zramswap.service

# 4. Atualizações automáticas (manutenção invisível) ----------------------------
#    Equivale a marcar, no Gerenciador de Atualizações > Editar > Preferências >
#    Automação, as opções de atualizar e de remover kernels/pacotes velhos.
passo "Ligando atualizações automáticas do Mint"
sudo mkdir -p /var/lib/linuxmint
sudo touch /var/lib/linuxmint/mintupdate-automatic-upgrades.enabled
sudo touch /var/lib/linuxmint/mintupdate-automatic-removals.enabled

# 5. Sensores de temperatura ----------------------------------------------------
passo "Detectando sensores"
sudo sensors-detect --auto >/dev/null 2>&1 || true

# 6. Git --------------------------------------------------------------------
passo "Configurando o git"
git config --global user.name  "$GIT_NOME"
git config --global user.email "$GIT_EMAIL"
git config --global init.defaultBranch main
git config --global pull.rebase false
# HTTP/1.1 evita o erro "curl 92 HTTP/2 stream was not closed cleanly"
# em conexão instável (internet rural, Wi-Fi fraco)
git config --global http.version HTTP/1.1
git config --global http.postBuffer 524288000

# 7. Filtro de luz azul contínuo (liga sozinho a cada login) --------------------
passo "Filtro de luz azul fixo em ${TEMPERATURA_FILTRO}K"
mkdir -p ~/.config/autostart
cat > ~/.config/autostart/filtro-luz-azul.desktop <<EOF
[Desktop Entry]
Type=Application
Name=Filtro de luz azul
Comment=Tela mais quente o tempo todo (redshift)
Exec=sh -c "sleep 5 && redshift -P -O ${TEMPERATURA_FILTRO}"
X-GNOME-Autostart-enabled=true
Hidden=false
EOF
redshift -P -O "$TEMPERATURA_FILTRO" >/dev/null 2>&1 || true

# 8. Terminal: prompt com hora, pasta e branch do git + atalhos -----------------
passo "Escrevendo ~/.bash_aliases"
[ -f ~/.bash_aliases ] && cp ~/.bash_aliases ~/.bash_aliases.bak.$(date +%Y%m%d-%H%M%S)
cat > ~/.bash_aliases <<'EOF'
# ---------- Prompt ----------
# Fica assim:
#   [21:50:03] guilherme@UL30VT-X1 ~/projetos/zmness (main)
#   $
__git_branch() {
  local b
  b=$(git symbolic-ref --short HEAD 2>/dev/null) || return
  echo " ($b)"
}
PS1='\[\e[0;90m\][\t]\[\e[0m\] \[\e[1;32m\]\u@\h\[\e[0m\] \[\e[1;34m\]\w\[\e[0;33m\]$(__git_branch)\[\e[0m\]\n\$ '

# ---------- Histórico com data e hora ----------
HISTTIMEFORMAT='%d/%m %H:%M:%S  '
HISTSIZE=10000
HISTFILESIZE=20000
HISTCONTROL=ignoreboth
shopt -s histappend

# ---------- Atalhos ----------
alias ll='ls -alFh --group-directories-first'
alias ..='cd ..'
alias ...='cd ../..'
alias atualizar='sudo apt update && sudo apt full-upgrade -y && flatpak update -y'
alias limpar='sudo apt autoremove --purge -y && sudo apt clean'
alias temps='sensors'
alias gpu='DRI_PRIME=1'          # ex.: gpu glxgears  -> roda na GeForce
alias meuip='hostname -I'
alias gs='git status'
alias gl='git log --oneline --graph --decorate -15'

# filtro 3500  -> muda a temperatura agora
# filtro off   -> desliga até o próximo login
filtro() {
  if [ "$1" = "off" ]; then redshift -x >/dev/null 2>&1
  else redshift -P -O "${1:-4000}" >/dev/null 2>&1; fi
}
EOF

# 9. Claude Desktop (beta oficial para Linux) -----------------------------------
#    Vem do repositório da Anthropic, então as atualizações chegam junto com as
#    do sistema (inclusive pelas atualizações automáticas do passo 4).
if [ "$MODO_DEV" = "1" ] && ! instalado claude-desktop; then
  passo "Instalando o Claude Desktop"
  CHAVE=/usr/share/keyrings/claude-desktop-archive-keyring.asc
  sudo curl -fsSLo "$CHAVE" https://downloads.claude.ai/claude-desktop/key.asc
  # Confere se a chave é mesmo da Anthropic antes de confiar no repositório
  if gpg --show-keys "$CHAVE" 2>/dev/null | grep -q 31DDDE24DDFAB679F42D7BD2BAA929FF1A7ECACE; then
    echo "deb [arch=amd64,arm64 signed-by=$CHAVE] https://downloads.claude.ai/claude-desktop/apt/stable stable main" \
      | sudo tee /etc/apt/sources.list.d/claude-desktop.list >/dev/null
    aptq update
    aptq install -y claude-desktop
  else
    echo "!! A chave baixada não confere com a da Anthropic. Pulei o Claude Desktop."
    sudo rm -f "$CHAVE"
  fi
else
  pular "$(instalado claude-desktop && echo 'Claude Desktop já instalado' || echo 'Claude Desktop: modo dev desligado')"
fi

# 10. Chrome, TeamViewer e VS Code ----------------------------------------------
#     Os três vêm dos sites oficiais e cadastram o próprio repositório, então
#     também passam a se atualizar junto com o sistema.
baixar_deb() {   # baixar_deb URL arquivo  (insiste se a internet cair)
  wget -c --tries=5 --timeout=30 -O "$2" "$1"
}
debs=$(mktemp -d)

if [ "$INSTALAR_CHROME" = "1" ] && ! instalado google-chrome-stable; then
  passo "Instalando o Google Chrome"
  baixar_deb https://dl.google.com/linux/direct/google-chrome-stable_current_amd64.deb "$debs/chrome.deb"
  aptq install -y "$debs/chrome.deb"
else
  pular "$(instalado google-chrome-stable && echo 'Google Chrome já instalado' || echo 'Google Chrome desligado no topo')"
fi

if [ "$INSTALAR_TEAMVIEWER" = "1" ] && ! instalado teamviewer; then
  passo "Instalando o TeamViewer"
  baixar_deb https://download.teamviewer.com/download/linux/teamviewer_amd64.deb "$debs/teamviewer.deb"
  aptq install -y "$debs/teamviewer.deb"
else
  pular "$(instalado teamviewer && echo 'TeamViewer já instalado' || echo 'TeamViewer desligado no topo')"
fi

if [ "$MODO_DEV" = "1" ] && ! instalado code; then
  passo "Instalando o VS Code"
  wget -qO- https://packages.microsoft.com/keys/microsoft.asc | gpg --dearmor > "$debs/microsoft.gpg"
  sudo install -D -o root -g root -m 644 "$debs/microsoft.gpg" /etc/apt/keyrings/packages.microsoft.gpg
  echo "deb [arch=amd64 signed-by=/etc/apt/keyrings/packages.microsoft.gpg] https://packages.microsoft.com/repos/code stable main" \
    | sudo tee /etc/apt/sources.list.d/vscode.list >/dev/null
  # Evita a pergunta "adicionar o repositório da Microsoft?" no meio da instalação
  echo "code code/add-microsoft-repo boolean false" | sudo debconf-set-selections
  aptq update
  aptq install -y code
else
  pular "$(instalado code && echo 'VS Code já instalado' || echo 'VS Code: modo dev desligado')"
fi

if [ "$INSTALAR_NAPS2" = "1" ] && ! instalado naps2; then
  passo "Instalando o NAPS2"
  # Versão .deb pelo repositório oficial (a Flatpak não enxerga todos os scanners)
  sudo mkdir -p /etc/apt/keyrings
  wget -qO- https://www.naps2.com/naps2-public.pgp | sudo gpg --dearmor --yes -o /etc/apt/keyrings/naps2.gpg
  echo "deb [signed-by=/etc/apt/keyrings/naps2.gpg] https://downloads.naps2.com ./" \
    | sudo tee /etc/apt/sources.list.d/naps2.list >/dev/null
  aptq update
  aptq install -y naps2
else
  pular "$(instalado naps2 && echo 'NAPS2 já instalado' || echo 'NAPS2 desligado no topo')"
fi
rm -rf "$debs"

# 11. Tema Windows 11 (opcional) ------------------------------------------------
#     Versão sem blur, de propósito: o desfoque pesa na placa Intel antiga.
# Nome que o instalador do Fluent dá à pasta: Fluent-round-Dark-compact etc.
case "$TEMA_COR" in light) _cor="-Light" ;; dark) _cor="-Dark" ;; *) _cor="" ;; esac
case "$TEMA_TAMANHO" in compact) _tam="-compact" ;; *) _tam="" ;; esac
TEMA="Fluent-round${_cor}${_tam}"
if [ "$INSTALAR_TEMA_FLUENT" = "1" ]; then
  if [ -d ~/.themes/"$TEMA" ] && [ -d ~/.local/share/icons/"$ICONES" ]; then
    pular "Tema Fluent e ícones $ICONES já instalados"
  else
  passo "Instalando o tema Fluent e os ícones $ICONES"
  tmp=$(mktemp -d)
  # Tenta até 3 vezes, porque a conexão às vezes cai no meio do download
  clonar() {
    local i
    for i in 1 2 3; do
      rm -rf "$2"
      git clone --depth=1 "$1" "$2" && return 0
      echo "Falhou (tentativa $i de 3). Tentando de novo em 5 s..."; sleep 5
    done
    return 1
  }
  if [ ! -d ~/.themes/"$TEMA" ]; then
    clonar https://github.com/vinceliuice/Fluent-gtk-theme.git "$tmp/gtk"
    # Instala só a variante escolhida (mais rápido que instalar todas)
    (cd "$tmp/gtk" && ./install.sh --tweaks round -c "$TEMA_COR" -s "$TEMA_TAMANHO")
  fi
  if [ ! -d ~/.local/share/icons/"$ICONES" ]; then
    case "$ICONES" in
      # Ícones do Windows 11 (instala Win11 e Win11-dark)
      Win11*) clonar https://github.com/yeyushengfan258/Win11-icon-theme.git "$tmp/icons" ;;
      *)      clonar https://github.com/vinceliuice/Fluent-icon-theme.git    "$tmp/icons" ;;
    esac
    (cd "$tmp/icons" && ./install.sh)
  fi
  rm -rf "$tmp"
  fi

  if command -v xfconf-query >/dev/null; then
    passo "Aplicando o visual"
    xfconf-query -c xsettings -p /Net/ThemeName     -s "$TEMA"
    xfconf-query -c xsettings -p /Net/IconThemeName -s "$ICONES"
    xfconf-query -c xsettings -p /Gtk/FontName      -s "$FONTE"
    # Terminal e fonte de código ficam no padrão do Mint. Desfaz a fonte Thin
    # que uma versão anterior deste script aplicava (ficava ruim de ler).
    if [ "$(xfconf-query -c xsettings -p /Gtk/MonospaceFontName 2>/dev/null)" = "Noto Sans Mono Thin 10" ]; then
      xfconf-query -c xsettings -p /Gtk/MonospaceFontName -s "Monospace 10"
      xfconf-query -c xfce4-terminal -p /font-use-system -r 2>/dev/null || true
    fi
    # Bordas e botões das janelas (só se o tema trouxer a parte do Xfwm)
    for d in ~/.themes/"$TEMA" /usr/share/themes/"$TEMA"; do
      if [ -d "$d/xfwm4" ]; then
        xfconf-query -c xfwm4 -p /general/theme      -s "$TEMA"
        xfconf-query -c xfwm4 -p /general/title_font -s "$FONTE_TITULO"
        break
      fi
    done
  else
    pular
  fi
else
  pular
  pular
fi

# 12. Barra de tarefas no estilo Windows 11 -------------------------------------
#     Dois estilos (ESTILO_BARRA no topo), da esquerda para a direita:
#       classica:     [Iniciar] [fixados] [janelas com nome] ......... [bandeja] [relógio]
#       centralizada: ...... [Iniciar] [fixados e abertos] ...... [bandeja] [relógio]
#     Os "......" são espaços que se esticam e empurram o resto.
#     Para trocar só a barra depois:  bash pos-instalacao-mint.sh barra classica pequenos
# >>> BARRA (não apague esta linha: o modo "barra" lê daqui até a marca do fim)

# Estilo atual, gravado na marca que o script deixa ao montar a barra
estilo_barra_atual() { echo "$ESTILO_BARRA $ICONES_BARRA"; }

# A barra já está montada com o estilo escolhido?
barra_win11_montada() {
  local marca=~/.config/xfce4/panel/.barra-win11
  if [ -f "$marca" ]; then
    [ "$(cat "$marca")" = "$(estilo_barra_atual)" ]
    return
  fi
  # Barra com dock montada à mão: não mexe
  xfconf-query -c xfce4-panel -lv 2>/dev/null | grep -qE '^/plugins/plugin-[0-9]+ +docklike$'
}

# Acha o .desktop de cada programa de FIXADOS que estiver instalado
fixados_instalados() {
  local nome d
  for nome in "${FIXADOS[@]}"; do
    for d in /usr/share/applications ~/.local/share/applications; do
      [ -f "$d/$nome.desktop" ] && { echo "$d/$nome.desktop"; break; }
    done
  done
}

montar_barra_win11() {
  local data cfg n=0 ids=() args=() fixados=() p P W C icone versao
  local altura icone_painel icone_dock icone_bandeja
  data=$(date +%Y%m%d-%H%M%S)
  cfg=~/.config/xfce4/panel
  mapfile -t fixados < <(fixados_instalados)

  # Tamanhos (em pixels)
  if [ "$ICONES_BARRA" = "grandes" ]; then
    altura=48; icone_painel=24; icone_dock=28; icone_bandeja=20
  else
    altura=30; icone_painel=16; icone_dock=20; icone_bandeja=16
  fi

  xq()   { xfconf-query -c xfce4-panel -p "$1" -n -t "$2" -s "$3"; }
  novo() { n=$((n + 1)); ids+=("$n"); xq "/plugins/plugin-$n" string "$1"; }
  tem_plugin() { [ -f "/usr/share/xfce4/panel/plugins/$1.desktop" ]; }
  espaco() {      # espaço transparente que se estica
    novo separator
    xq "/plugins/plugin-$n/style"  uint 0
    xq "/plugins/plugin-$n/expand" bool true
  }
  atalhos() {     # um atalho na barra para cada programa fixado
    for p in "${fixados[@]}"; do
      novo launcher
      mkdir -p "$cfg/launcher-$n"
      cp "$p" "$cfg/launcher-$n/"
      xfconf-query -c xfce4-panel -p "/plugins/plugin-$n/items" -n -a -t string -s "$(basename "$p")"
    done
  }
  janelas() {     # botões das janelas abertas; $1 = true mostra o nome ao lado
    novo tasklist
    xq "/plugins/plugin-$n/show-labels"  bool "$1"
    xq "/plugins/plugin-$n/flat-buttons" bool true
    xq "/plugins/plugin-$n/show-handle"  bool false
  }

  # Guarda a barra atual antes de mexer (nada é apagado)
  if xfce4-panel-profiles save ~/painel-antes-win11-"$data".tar.bz2 >/dev/null 2>&1; then
    echo "Barra antiga guardada. Para voltar a ela:"
    echo "  xfce4-panel-profiles load ~/painel-antes-win11-$data.tar.bz2"
  fi
  # Configurações antigas dos itens da barra vão para uma pasta de backup
  [ -d "$cfg" ] && mv "$cfg" "$cfg.bak.$data"
  mkdir -p "$cfg"

  # Começa do zero (é o mesmo que o xfce4-panel-profiles faz ao carregar)
  xfconf-query -c xfce4-panel -p /panels  -r -R 2>/dev/null || true
  xfconf-query -c xfce4-panel -p /plugins -r -R 2>/dev/null || true

  # Na centralizada, um espaço antes empurra o Iniciar para o meio
  [ "$ESTILO_BARRA" = "centralizada" ] && espaco

  # Botão Iniciar: Whisker Menu arrumado como o Iniciar do Windows 11
  #   pesquisa no topo; fileira fina de categorias (só ícones) logo abaixo;
  #   grade dos fixados com o nome embaixo de cada ícone; na faixa de baixo,
  #   foto e nome à esquerda e os botões (Configurações, Bloquear, Reiniciar,
  #   Desligar) à direita.
  novo whiskermenu
  W="/plugins/plugin-$n"
  xq "$W/view-mode"                      int  0     # grade de ícones
  xq "$W/default-category"               int  0     # abre nos Favoritos (os fixados)
  xq "$W/launcher-show-name"             bool true  # nome embaixo do ícone
  xq "$W/launcher-show-description"      bool false
  xq "$W/launcher-icon-size"             int  2     # 32 px, como os fixados do Win11
  xq "$W/position-search-alternate"      bool false # pesquisa no topo
  xq "$W/position-categories-horizontal" bool true  # categorias numa fileira, não na lateral
  xq "$W/position-categories-alternate"  bool false # fileira logo abaixo da pesquisa
  xq "$W/category-show-name"             bool false # categorias só como ícones
  xq "$W/category-icon-size"             int  0     # 16 px
  xq "$W/position-profile-alternate"     bool true  # foto, nome e botões embaixo
  xq "$W/position-commands-alternate"    bool false # botões na faixa de baixo, à direita
  xq "$W/profile-shape"                  int  0     # foto redonda
  xq "$W/show-button-title"              bool false
  xq "$W/menu-width"                     int  640
  xq "$W/menu-height"                    int  620
  for C in switchuser logoutuser suspend hibernate logout menueditor profile; do
    xq "$W/show-command-$C" bool false
  done
  for C in settings lockscreen restart shutdown; do
    xq "$W/show-command-$C" bool true
  done
  # Logo do Windows 11 colorido no botão (vem com os ícones Win11)
  icone=~/.local/share/icons/Win11/status/32/start-here.svg
  [ -f "$icone" ] && xq "$W/button-icon" string "$icone"
  # Fixados na grade do menu
  if [ ${#fixados[@]} -gt 0 ]; then
    args=()
    for p in "${fixados[@]}"; do args+=(-t string -s "$(basename "$p")"); done
    xfconf-query -c xfce4-panel -p "$W/favorites" -n -a "${args[@]}"
  fi

  if [ "$ESTILO_BARRA" = "classica" ]; then
    # Como o Windows 11 com "Combinar botões: Nunca": cada janela com o nome
    atalhos
    janelas true
  elif tem_plugin docklike; then
    # Dock: programas fixados e abertos no mesmo lugar, como no Windows 11.
    # O tamanho do ícone é fixado; sem isso o dock usa 80% da altura da barra.
    novo docklike
    {
      echo "[user]"
      echo "forceIconSize=true"
      echo "iconSize=$icone_dock"
      if [ ${#fixados[@]} -gt 0 ]; then printf 'pinned='; printf '%s;' "${fixados[@]}"; echo; fi
    } > "$cfg/docklike-$n.rc"
  else
    # Sem o dock: atalhos + botões de janela só com ícone
    atalhos
    janelas false
  fi

  espaco

  # Bandeja (rede, atualizações...), som, energia e notificações, se existirem
  for p in systray xapp-status-plugin pulseaudio power-manager-plugin notification-plugin; do
    tem_plugin "$p" || continue
    novo "$p"
    if [ "$p" = "systray" ]; then
      # Uma fileira só (sem isso os ícones pequenos ficam empilhados em duas)
      xq "/plugins/plugin-$n/single-row"   bool true
      xq "/plugins/plugin-$n/square-icons" bool false
      xq "/plugins/plugin-$n/icon-size"    int  "$icone_bandeja"
    fi
  done

  # Relógio em duas linhas: hora em cima, data embaixo
  novo clock
  xq "/plugins/plugin-$n/mode"                uint   2   # digital
  xq "/plugins/plugin-$n/digital-layout"      uint   1   # hora e depois data
  xq "/plugins/plugin-$n/digital-time-format" string "%H:%M"
  xq "/plugins/plugin-$n/digital-date-format" string "%d/%m/%Y"
  xq "/plugins/plugin-$n/tooltip-format"      string "%A, %d de %B de %Y"
  if [ "$ICONES_BARRA" != "grandes" ]; then
    # Letra um pouco menor para as duas linhas caberem na barra de 30 px
    xq "/plugins/plugin-$n/digital-time-font" string "Inter 9"
    xq "/plugins/plugin-$n/digital-date-font" string "Inter 8"
  fi

  # A barra em si: embaixo, largura toda, travada
  P=/panels/panel-1
  xfconf-query -c xfce4-panel -p /panels -n -a -t int -s 1
  args=()
  for p in "${ids[@]}"; do args+=(-t int -s "$p"); done
  xfconf-query -c xfce4-panel -p "$P/plugin-ids" -n -a "${args[@]}"
  xq "$P/position"        string "p=8;x=0;y=0"
  xq "$P/mode"            uint   0     # horizontal
  xq "$P/size"            uint   "$altura"
  xq "$P/nrows"           uint   1
  xq "$P/icon-size"       uint   "$icone_painel"
  xq "$P/position-locked" bool   true
  # A largura mudou de tipo no Xfce 4.20 (antes era número inteiro)
  versao=$(xfce4-panel --version 2>/dev/null | grep -oE '[0-9]+\.[0-9]+' | head -n1)
  if [ "$(printf '%s\n4.19\n' "${versao:-4.18}" | sort -V | head -n1)" = "4.19" ]; then
    xq "$P/length" double 100
  else
    xq "$P/length" uint 100
  fi
  if [ "$TEMA_COR" = "dark" ]; then xq "$P/dark-mode" bool true; fi

  # Reinicia a barra para ela ler tudo de novo. O dock é fechado antes para
  # não regravar por cima a configuração que acabamos de escrever.
  pkill '^panel-[0-9]+-dockl' 2>/dev/null || true
  if pgrep -x xfce4-panel >/dev/null; then
    xfce4-panel -r
  else
    (setsid xfce4-panel >/dev/null 2>&1 &)
  fi
  estilo_barra_atual > "$cfg/.barra-win11"
  echo "Barra montada ($ESTILO_BARRA, ícones $ICONES_BARRA): ${#fixados[@]} programa(s) fixado(s)."
}
# <<< BARRA

if [ ! -f "$PAINEL_SALVO" ] && [[ "$REPO_RAW" != *SEU-USUARIO* ]]; then
  PAINEL_SALVO="$(mktemp -d)/painel-win11.tar.bz2"
  wget -q --tries=5 -O "$PAINEL_SALVO" "$REPO_RAW/painel-win11.tar.bz2" || rm -f "$PAINEL_SALVO"
fi
modo_barra=nada; motivo_barra="Barra de tarefas: BARRA_WIN11=0 no topo"
if [ -s "$PAINEL_SALVO" ]; then
  modo_barra=salva; nome_barra="Restaurando a barra de tarefas salva"
elif ! command -v xfconf-query >/dev/null; then
  motivo_barra="Barra de tarefas: Xfce não encontrado"
elif [ "$BARRA_WIN11" = "2" ] || { [ "$BARRA_WIN11" = "1" ] && ! barra_win11_montada; }; then
  modo_barra=win11; nome_barra="Montando a barra ($ESTILO_BARRA, ícones $ICONES_BARRA)"
elif [ "$BARRA_WIN11" = "1" ]; then
  motivo_barra="Barra já montada no estilo $ESTILO_BARRA, ícones $ICONES_BARRA"
fi
if [ "$modo_barra" = "nada" ]; then
  pular "$motivo_barra"
else
  passo "$nome_barra"
  case "$modo_barra" in
    salva) xfce4-panel-profiles load "$PAINEL_SALVO" ;;
    win11) montar_barra_win11 ;;
  esac
fi

# 13. Sem bloqueio de tela por tempo (a bateria está morta: vive na tomada) -----
#     Continua bloqueando se você apertar Ctrl+Alt+L ou ao voltar da suspensão.
passo "Tirando o bloqueio de tela por tempo"
if command -v xfconf-query >/dev/null; then
  xfc() { xfconf-query -c "$1" -p "$2" -n -t "$3" -s "$4" 2>/dev/null || true; }
  xfc xfce4-screensaver   /saver/enabled                          bool false
  xfc xfce4-screensaver   /saver/idle-activation/enabled          bool false
  xfc xfce4-screensaver   /lock/enabled                           bool false
  xfc xfce4-power-manager /xfce4-power-manager/blank-on-ac        int 0
  xfc xfce4-power-manager /xfce4-power-manager/dpms-on-ac-sleep   int 0
  xfc xfce4-power-manager /xfce4-power-manager/dpms-on-ac-off     int "$APAGAR_TELA_MIN"
fi

# 13b. Histórico da área de transferência no Super+V (igual ao Win+V) -----------
passo "Área de transferência no Super+V"
if command -v xfconf-query >/dev/null; then
  xfconf-query -c xfce4-keyboard-shortcuts -p "/commands/custom/<Super>v" \
    -n -t string -s "xfce4-clipman-history" 2>/dev/null || true
  # O pacote do Clipman já liga ele a cada login (/etc/xdg/autostart).
  # Remove a entrada duplicada que versões antigas deste script criavam
  # (era ela que causava o aviso "já está em execução" ao ligar).
  rm -f ~/.config/autostart/clipman.desktop
  pgrep -x xfce4-clipman >/dev/null || (setsid xfce4-clipman >/dev/null 2>&1 &)
fi

# 14. Impressora HP (rede Wi-Fi ou USB, sem driver: "IPP Everywhere") -----------
if [ "$CONFIGURAR_IMPRESSORA" = "1" ]; then
  passo "Procurando a impressora HP"
  sudo systemctl enable --now cups ipp-usb >/dev/null 2>&1 || true
  sleep 5
  uri=$(sudo lpinfo --include-schemes dnssd -v 2>/dev/null \
        | grep -i '_ipp._tcp' | grep -iE 'smart%20tank|hp' | head -n1 | awk '{print $2}')
  if [ -n "$uri" ] && sudo lpadmin -p HP-Smart-Tank -E -v "$uri" -m everywhere 2>/dev/null; then
    sudo lpoptions -d HP-Smart-Tank >/dev/null
    echo "Impressora configurada como HP-Smart-Tank e definida como padrão."
  else
    echo "Não achei a HP. Confira se ela está ligada e na mesma rede (ou no USB)"
    echo "e adicione em: Menu > Impressoras > Adicionar. Ou rode o script de novo."
  fi
else
  pular
fi

# 15. Firewall ------------------------------------------------------------------
if [ "$LIGAR_FIREWALL" = "1" ]; then
  passo "Ligando o firewall"
  sudo ufw --force enable >/dev/null
else
  pular
fi

# -----------------------------------------------------------------------------
passo "Pronto!"
echo "Feche e abra o terminal para ver o prompt novo."
echo "Backup do .bash_aliases antigo (se havia): ~/.bash_aliases.bak.*"
