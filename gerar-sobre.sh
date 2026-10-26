#!/bin/bash
# ==============================================================================
# gerar-sobre.sh - preenche um modelo SVG (feito no VectorCraft) com os dados
# reais da máquina e gera a imagem final.
#
# Uso:  gerar-sobre.sh [modelo.svg] [saida.png]
#
# Marcadores que devem existir como TEXTO no modelo SVG:
#   @@OS@@  @@DE@@  @@VERSAO@@  @@CPU@@  @@GPU@@  @@RAM@@
#   @@DISCO@@  @@FS@@  @@EO@@ (espaço ocupado)  @@EL@@ (espaço livre)
# ==============================================================================

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PADRAO_MODELO="/usr/share/nilce/sobre-modelo.svg"
[ -f "$SCRIPT_DIR/sobre-modelo.svg" ] && PADRAO_MODELO="$SCRIPT_DIR/sobre-modelo.svg"

MODELO="${1:-$PADRAO_MODELO}"
SAIDA="${2:-/usr/share/backgrounds/cosmic/nilce-sobre.png}"

[ -f "$MODELO" ] || { echo "❌ Modelo não encontrado: $MODELO"; exit 1; }

# --- Dependências -------------------------------------------------------------
# O restante (sed, awk, lsblk, findmnt) já vem no sistema; só falta o renderizador.
if ! command -v rsvg-convert >/dev/null 2>&1; then
    echo "📦 Instalando a dependência librsvg2-bin..."
    if [ "$EUID" -eq 0 ]; then
        apt-get update -qq && apt-get install -y librsvg2-bin
    else
        sudo apt-get update -qq && sudo apt-get install -y librsvg2-bin
    fi
    command -v rsvg-convert >/dev/null 2>&1 \
        || echo "⚠️ Não consegui instalar o librsvg2-bin (sem internet ou sem permissão?)."
fi

# --- Coleta dos dados (independente do idioma do sistema) ---------------------

# Sistema operacional, em formato curto (ex.: Pop!_OS 24.04 LTS).
# Não usa o PRETTY_NAME: numa ISO feita no Cubic ele vira um texto longo
# ("Pop_OS 24.04 Education amd64 (Cubic ...)") que estoura a caixa da imagem.
OS=$(
    . /etc/os-release
    case "$ID" in
        pop) NOME_OS="Pop!_OS" ;;
        *)   NOME_OS="${NAME:-Linux}" ;;
    esac
    RESULT="$NOME_OS $VERSION_ID"
    # Versões .04 de anos pares são LTS (22.04, 24.04, 26.04...)
    [[ "$VERSION_ID" =~ ^[0-9]*[02468]\.04$ ]] && RESULT="$RESULT LTS"
    echo "$RESULT"
)

# Ambiente de desktop
DE="${XDG_CURRENT_DESKTOP:-COSMIC}"

# Formato de disco da raiz (ex.: Ext4)
FS=$(findmnt -no FSTYPE / | sed 's/^./\U&/')

# Processador (ex.: Intel Celeron N4020)
CPU=$(grep -m1 'model name' /proc/cpuinfo | cut -d: -f2- \
      | sed -e 's/(R)//g' -e 's/(TM)//g' -e 's/ CPU//' -e 's/ @.*//' \
            -e 's/ w\/.*//' -e 's/ with .*//' \
            -e 's/^ *//' -e 's/  */ /g')

# Memória RAM total, arredondada (ex.: 4 GB)
RAM=$(awk '/^MemTotal/ {printf "%d GB", ($2/1024/1024)+0.5}' /proc/meminfo)

# Tipo de disco (ex.: SSD SATA, SSD NVME, HD SATA, eMMC)
SRC=$(findmnt -no SOURCE /)
DEV=$(lsblk -nsro NAME,TYPE "$SRC" 2>/dev/null | awk '$2=="disk"{print $1; exit}')
DISCO="Desconhecido"
if [ -n "$DEV" ]; then
    ROTA=$(cat "/sys/block/$DEV/queue/rotational" 2>/dev/null)
    TRAN=$(lsblk -dno TRAN "/dev/$DEV" 2>/dev/null | tr -d ' ')
    case "$DEV" in
        mmcblk*) DISCO="eMMC" ;;
        *)
            if [ "$ROTA" = "1" ]; then TIPO="HD"; else TIPO="SSD"; fi
            DISCO="$TIPO ${TRAN^^}"
            DISCO="${DISCO% }"
            ;;
    esac
fi

# Versão exata do COSMIC (ex.: 1.11.0)
VERSAO=""
V=$(dpkg-query -W -f='${Version}' cosmic-session 2>/dev/null)
if [ -n "$V" ]; then
    V="${V#*:}"                       # remove prefixo de época do dpkg, se houver
    VERSAO="${V%%~*}"                 # extrai a versão limpa (ex.: 1.11.0)
    VERSAO="${VERSAO%%-*}"            # remove revisões do pacote
fi

# Placa de vídeo (ex.: Intel UHD Graphics 600)
GPU="Não detectada"
if command -v lspci >/dev/null 2>&1; then
    LINHA=$(LC_ALL=C lspci -mm 2>/dev/null | awk -F'"' '$2 ~ /VGA|3D|Display/ {print $4 "|" $6; exit}')
    if [ -n "$LINHA" ]; then
        FAB="${LINHA%%|*}"
        MOD="${LINHA#*|}"
        case "$FAB" in
            *Intel*)                         FAB="Intel" ;;
            *AMD*|*ATI*|*Advanced\ Micro*)   FAB="AMD" ;;
            *NVIDIA*)                        FAB="NVIDIA" ;;
        esac
        # Fica só com o nome comercial entre colchetes, se houver
        if [[ "$MOD" == *"["*"]"* ]]; then
            MOD="${MOD#*\[}"
            MOD="${MOD%%]*}"
        fi
        MOD="${MOD%% / *}"            # "A / B" -> "A"
        GPU="$FAB $MOD"
    fi
fi

# Espaço em disco da raiz. Divide por 1024^3 (como o Windows faz) e escreve "GB".
read -r USADO LIVRE <<< "$(df -B1 --output=used,avail / | tail -1)"
fmt_gb() { awk -v b="$1" 'BEGIN { printf "%.1f GB", b/1073741824 }' | sed 's/\./,/'; }
EO=$(fmt_gb "$USADO")
EL=$(fmt_gb "$LIVRE")

# Limites para o texto não estourar a caixa da imagem
CPU="${CPU:0:30}"
GPU="${GPU:0:30}"

# --- Substituição dos marcadores ---------------------------------------------

# Escapa para XML e para o sed
esc() {
    printf '%s' "$1" \
    | sed -e 's/&/\&amp;/g' -e 's/</\&lt;/g' -e 's/>/\&gt;/g' \
    | sed -e 's/[\\|&]/\\&/g'
}

TMP=$(mktemp --suffix=.svg)
# "@@\?" aceita tanto @@CPU@@ quanto @CPU@ (um @ só, erro comum de digitação)
sed -e "s|@@\?OS@@\?|$(esc "$OS")|g" \
    -e "s|@@\?DE@@\?|$(esc "$DE")|g" \
    -e "s|@@\?FS@@\?|$(esc "$FS")|g" \
    -e "s|@@\?VERSAO@@\?|$(esc "$VERSAO")|g" \
    -e "s|@@\?CPU@@\?|$(esc "$CPU")|g" \
    -e "s|@@\?GPU@@\?|$(esc "$GPU")|g" \
    -e "s|@@\?EO@@\?|$(esc "$EO")|g" \
    -e "s|@@\?EL@@\?|$(esc "$EL")|g" \
    -e "s|@@\?RAM@@\?|$(esc "$RAM")|g" \
    -e "s|@@\?DISCO@@\?|$(esc "$DISCO")|g" \
    "$MODELO" > "$TMP"

# Se o modelo já traz "Pop!_OS" escrito antes do marcador, não repete o nome
sed -i 's/Pop!_OS Pop!_OS/Pop!_OS/g' "$TMP"

# Avisa se sobrou algum marcador sem trocar (ex.: texto quebrado em partes no SVG)
SOBRAS=$(grep -o '@@\?[A-Z]\+@@\?' "$TMP" | sort -u | tr '\n' ' ')
[ -n "$SOBRAS" ] && echo "⚠️ Marcadores NÃO substituídos no modelo: $SOBRAS (confira o texto no SVG)"

echo "OS: $OS | DE: $DE $VERSAO | CPU: $CPU | GPU: $GPU | RAM: $RAM | Disco: $DISCO ($FS) | Ocupado: $EO | Livre: $EL"

# --- Renderização -------------------------------------------------------------

mkdir -p "$(dirname "$SAIDA")"
OK=0
if command -v rsvg-convert >/dev/null 2>&1; then
    rsvg-convert -o "$SAIDA" "$TMP" && OK=1
elif command -v convert >/dev/null 2>&1; then
    convert -background none "$TMP" "$SAIDA" 2>/dev/null && OK=1
fi

if [ "$OK" -eq 1 ] && [ -s "$SAIDA" ]; then
    rm -f "$TMP"
    echo "✅ Imagem gerada em $SAIDA"
else
    cp "$TMP" "${SAIDA%.png}.svg"
    rm -f "$TMP"
    echo "⚠️ Não consegui gerar o PNG. Instale o renderizador: sudo apt install librsvg2-bin"
    echo "   O SVG já preenchido foi salvo em ${SAIDA%.png}.svg"
    exit 1
fi
