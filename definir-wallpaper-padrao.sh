#!/bin/bash
# ==============================================================================
# definir-wallpaper-padrao.sh
# Define o wallpaper padrão do COSMIC (o que novos usuários recebem) usando um
# arquivo que já está em /usr/share/backgrounds/cosmic/.
#
# Uso:
#   sudo ./definir-wallpaper-padrao.sh <arquivo ou caminho> [raiz]
#   (aceita só o nome de um arquivo que já está na pasta cosmic/, ou o caminho
#    de qualquer imagem: ela é copiada para a pasta cosmic/ automaticamente)
#
# Exemplos:
#   # Na ISO (Cubic) - "raiz" é a pasta custom-root:
#   sudo ./definir-wallpaper-padrao.sh nilce.png /home/dixycat17/Nilce/custom-root
#   # No sistema já instalado:
#   sudo ./definir-wallpaper-padrao.sh nilce.png
#
# Sem argumentos, lista os arquivos disponíveis.
# ==============================================================================

ARQ="$1"
RAIZ="${2:-}"
RAIZ="${RAIZ%/}"            # vazio = sistema atual
USUARIO="professor-nilce"

PASTA="$RAIZ/usr/share/backgrounds/cosmic"
CONF="$RAIZ/usr/share/cosmic/com.system76.CosmicBackground/v1/all"

if [ "$EUID" -ne 0 ]; then
    echo "❌ Rode com sudo."
    exit 1
fi

if [ -z "$ARQ" ]; then
    echo "Uso: sudo $0 <arquivo> [raiz]"
    echo
    echo "Arquivos em $PASTA:"
    ls -1 "$PASTA" 2>/dev/null || echo "  (pasta não encontrada)"
    exit 1
fi

# Se vier um caminho de arquivo (ex.: /usr/share/backgrounds/sobre-sistema.png),
# copia a imagem para a pasta cosmic/ e passa a usar só o nome.
if [ ! -f "$PASTA/$ARQ" ] && [ -f "$ARQ" ]; then
    mkdir -p "$PASTA"
    install -m 644 "$ARQ" "$PASTA/$(basename "$ARQ")"
    echo "📥 Imagem copiada para $PASTA/$(basename "$ARQ")"
    ARQ="$(basename "$ARQ")"
fi

case "$ARQ" in
    */*|*\"*|*\\*|*\&*|*\|*)
        echo "❌ Use só o NOME do arquivo (sem pasta) e sem os caracteres \" \\ & |"
        exit 1 ;;
esac

if [ ! -f "$PASTA/$ARQ" ]; then
    echo "❌ Arquivo não encontrado: $PASTA/$ARQ"
    echo "Arquivos disponíveis:"
    ls -1 "$PASTA" 2>/dev/null
    exit 1
fi

# IMPORTANTE: o caminho gravado na configuração é o que o sistema FINAL enxerga,
# nunca com o prefixo do custom-root.
CAMINHO="/usr/share/backgrounds/cosmic/$ARQ"
chmod 644 "$PASTA/$ARQ"

# Troca só a linha "source: Path(...)" de um arquivo de configuração existente
trocar_source() {
    local f="$1"
    grep -qE 'source: *Path\("' "$f" || return 1
    [ -f "$f.bak-nilce" ] || cp -a "$f" "$f.bak-nilce"
    sed -i -E "s|source: *Path\(\"[^\"]*\"\)|source: Path(\"$CAMINHO\")|" "$f"
}

# --- Padrão do sistema (vale para usuários novos e para a tela de bloqueio) ---
mkdir -p "$(dirname "$CONF")"
if [ -f "$CONF" ] && trocar_source "$CONF"; then
    echo "✔️ Padrão do sistema atualizado: $CONF"
else
    [ -f "$CONF" ] && cp -a "$CONF" "$CONF.bak-nilce"
    cat > "$CONF" << EOF_CONF
(
    output: "all",
    source: Path("$CAMINHO"),
    filter_by_theme: false,
    rotation_frequency: 300,
    filter_method: Lanczos,
    scaling_mode: Zoom,
    sampling_method: Alphanumeric,
)
EOF_CONF
    chmod 644 "$CONF"
    echo "⚠️ Arquivo de padrão ausente ou em outro formato: criei um novo em $CONF"
    echo "   Confira depois de instalar se o wallpaper aparece (o formato pode variar entre versões)."
fi

# --- Configuração por usuário -------------------------------------------------
# A configuração do usuário tem prioridade sobre o padrão do sistema, então
# gravamos também nela (é o mesmo arquivo que o COSMIC Settings escreve).
aplicar_em() {
    # $1 = pasta .config, $2 = usuário dono (vazio = root)
    local base="$1" dono="$2"
    local uc="$base/cosmic/com.system76.CosmicBackground/v1/all"

    if [ -n "$dono" ]; then
        runuser -u "$dono" -- mkdir -p "$(dirname "$uc")" || return 1
    else
        mkdir -p "$(dirname "$uc")"
    fi

    if [ -f "$uc" ] && trocar_source "$uc"; then
        :
    else
        [ -f "$uc" ] && cp -a "$uc" "$uc.bak-nilce"
        cp "$CONF" "$uc"
    fi
    [ -n "$dono" ] && chown "$dono:$dono" "$uc"
    chmod 644 "$uc"
}

# Usuários criados depois (inclusive os do instalador) recebem a configuração pelo /etc/skel
aplicar_em "$RAIZ/etc/skel/.config" ""
echo "✔️ Configuração incluída no /etc/skel (vale para usuários novos)."

# No sistema instalado: atualiza o aluno e quem chamou o script com sudo
if [ -z "$RAIZ" ]; then
    for u in "$USUARIO" "${SUDO_USER:-}"; do
        [ -n "$u" ] && [ "$u" != "root" ] && id "$u" >/dev/null 2>&1 || continue
        home=$(getent passwd "$u" | cut -d: -f6)
        [ -d "$home" ] || continue
        if aplicar_em "$home/.config" "$u"; then
            echo "✔️ Configuração do usuário $u atualizada."
        fi
    done
    echo "   Se usa o molde (DeepFreeze), atualize-o: sudo /usr/local/bin/atualizar-molde-aluno.sh"
    echo "   Se o papel de parede não mudar na hora, saia da sessão e entre de novo."
fi

echo "✅ Wallpaper padrão: $CAMINHO"
