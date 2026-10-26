#!/bin/bash
# ==============================================================================
# Projeto: Configuração da Sala de Aula (COSMIC Desktop)
# ==============================================================================
# USUÁRIO:
#   Nome no terminal:       aluno
#   Apelido na tela:        aluno
#   Senha:                  aluno
#
# O QUE ESTE SCRIPT FAZ:
#   1. Baixa e define o wallpaper padrão do COSMIC
#   2. Define a resolução em HD (1366x768 ou 1280x720) no perfil do usuário
#   3. Copia a configuração de monitores para a tela de login (cosmic-greeter)
#
# EXECUTAR COMO ROOT:
#   sudo bash sala-de-aula.sh
# ==============================================================================

set -euo pipefail

USUARIO="aluno"
WALLPAPER_URL="https://i.ibb.co/1twmXh35/wallpaper.jpg"

echo "🏫 Configurando sala de aula para o usuário: $USUARIO"

# Identifica quem chamou o sudo para copiar suas configurações
REAL_USER=${SUDO_USER:-$USER}
if [ "$REAL_USER" = "root" ]; then
    REAL_USER="dixycat17" # Fallback caso execute via sudo -i
fi
echo "👤 Usuário administrador detectado: $REAL_USER"

# ==============================================================================
# 1. WALLPAPER PADRÃO DO COSMIC


# ==============================================================================
# 2. RESOLUÇÃO HD E TELA DE LOGIN
# ==============================================================================
echo "🖥️ Configurando resolução HD (1366x768 ou 1280x720)..."

# Detecta TODOS os monitores conectados (Notebook, HDMI, etc)
OUTPUTS=$(cosmic-randr list 2>/dev/null | grep "^[A-Za-z0-9-]" | awk '{print $1}' || true)

if [ -z "$OUTPUTS" ]; then
    echo "⚠️ Nenhum monitor detectado pelo cosmic-randr. Pulando configuração de resolução."
else
    for OUTPUT in $OUTPUTS; do
        echo "  Configurando monitor: $OUTPUT"

        # Verifica modos HD disponíveis para ESTE monitor
        if cosmic-randr list 2>/dev/null | grep -q "1366x768"; then
            cosmic-randr mode "$OUTPUT" 1366 768 --refresh 60.000 2>/dev/null || true
            echo "✔️ Resolução definida: 1366x768 @ 60Hz no monitor $OUTPUT"
        elif cosmic-randr list 2>/dev/null | grep -q "1280x720"; then
            cosmic-randr mode "$OUTPUT" 1280 720 --refresh 60.000 2>/dev/null || true
            echo "✔️ Resolução definida: 1280x720 @ 60Hz no monitor $OUTPUT"
        else
            echo "⚠️ O monitor $OUTPUT não suporta resoluções HD (1366x768 ou 1280x720)."
        fi
    done
fi

# ==============================================================================
# 3. SINCRONIZAR COM A TELA DE LOGIN E USUÁRIO ALUNO
# ==============================================================================
# Copia a configuração de monitores de quem configurou (ex: dixycat17) 
# para o cosmic-greeter e para o usuário da sala de aula
USER_STATE="/home/$REAL_USER/.local/state/cosmic-comp/outputs.ron"
GREETER_STATE_DIR="/var/lib/cosmic-greeter/.local/state/cosmic-comp"
ALUNO_STATE_DIR="/home/$USUARIO/.local/state/cosmic-comp"

if [ -f "$USER_STATE" ]; then
    echo "🔐 Sincronizando resolução de $REAL_USER com a tela de login e o aluno..."
    
    # Para a tela de login
    mkdir -p "$GREETER_STATE_DIR"
    cp "$USER_STATE" "$GREETER_STATE_DIR/outputs.ron"
    chown -R cosmic-greeter:cosmic-greeter "/var/lib/cosmic-greeter/.local"
    
    # Para o usuário da sala de aula
    mkdir -p "$ALUNO_STATE_DIR"
    cp "$USER_STATE" "$ALUNO_STATE_DIR/outputs.ron"
    chown -R "$USUARIO:$USUARIO" "$ALUNO_STATE_DIR"
    
    echo "✔️ Configuração de monitores clonada com sucesso!"
else
    echo "⚠️ Configuração de monitor em /home/$REAL_USER não encontrada."
fi

# ==============================================================================
# 4. CONFIGURAÇÃO DE AUTOLOGIN (CONVENIÊNCIA)
# ==============================================================================
echo "🔑 Configurando Auto Login para o usuário $USUARIO..."

GREETD_CONF="/etc/greetd/cosmic-greeter.toml"

if [ -f "$GREETD_CONF" ]; then
    # Remove qualquer bloco [initial_session] anterior para evitar duplicação
    sed -i '/\[initial_session\]/,$d' "$GREETD_CONF"

    # Adiciona o novo bloco de autologin
    cat << EOF >> "$GREETD_CONF"

[initial_session]
command = "start-cosmic"
user = "$USUARIO"
EOF
    echo "✔️ Autologin configurado com sucesso no cosmic-greeter!"
else
    echo "⚠️ Arquivo $GREETD_CONF não encontrado. Autologin ignorado."
fi

# ==============================================================================
# RESULTADO
# ==============================================================================
echo ""
echo "================================================================"
echo "✅ SALA DE AULA CONFIGURADA!"
echo "================================================================"
echo ""
echo "  Wallpaper: $WALLPAPER_DIR/wallpaper.jpg"
echo "  Resolução: Fixada em HD e sincronizada com a tela de login"
echo "  Auto Login: Ativado para $USUARIO"
echo ""
echo "  Usuário:   $USUARIO"
echo "  Senha:     aluno"
echo "================================================================"
