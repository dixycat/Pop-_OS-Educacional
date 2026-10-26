#!/bin/bash
# ==============================================================================
# DeepFreeze — Restaura a sessão do aluno no boot
# ==============================================================================
# Este script é gerado automaticamente pelo deploy-nilce.sh e também
# instalado em /usr/local/bin/limpa-aluno.sh. Esta cópia é para referência.
# ==============================================================================

USUARIO="professor-nilce"

# 1. Tira a blindagem do Flatpak para o rsync poder sobrescrever as coisas
chattr -R -i "/home/$USUARIO/.local/share/flatpak" 2>/dev/null || true

# 2. Restaura a pasta molde (apaga tudo que o aluno fez)
rsync -aH --delete "/root/$USUARIO/" "/home/$USUARIO/"

# 3. Garante que o aluno é dono de tudo (para poder logar e usar o desktop)
chown -R "$USUARIO:$USUARIO" "/home/$USUARIO/"

# 4. RESTAURAÇÃO E BLOQUEIO DAS PASTA DO FLATPAK (Shop de Vidro)
chattr -R -i "/home/$USUARIO/.local/share/flatpak" 2>/dev/null || true
chattr -i "/home/$USUARIO/.cache/flatpak" 2>/dev/null || true

mkdir -p "/home/$USUARIO/.local/share/flatpak/app" 2>/dev/null || true
mkdir -p "/home/$USUARIO/.local/share/flatpak/runtime" 2>/dev/null || true
mkdir -p "/home/$USUARIO/.local/share/flatpak/repo/objects" 2>/dev/null || true
mkdir -p "/home/$USUARIO/.local/share/flatpak/repo/tmp" 2>/dev/null || true
mkdir -p "/home/$USUARIO/.cache/flatpak" 2>/dev/null || true

# O aluno pode ler/executar os applets existentes dentro de app/
chown -R "$USUARIO:$USUARIO" "/home/$USUARIO/.local/share/flatpak/app" 2>/dev/null || true

# Estrutura pertencente a root:root (755) -> permite leitura/execução, mas impede criar novos apps e escrever no repo
chown root:root "/home/$USUARIO/.local/share/flatpak" 2>/dev/null || true
chmod 755 "/home/$USUARIO/.local/share/flatpak" 2>/dev/null || true

chown -R root:root "/home/$USUARIO/.local/share/flatpak/repo" 2>/dev/null || true
chmod -R 755 "/home/$USUARIO/.local/share/flatpak/repo" 2>/dev/null || true

chown root:root "/home/$USUARIO/.local/share/flatpak/app" 2>/dev/null || true
chmod 755 "/home/$USUARIO/.local/share/flatpak/app" 2>/dev/null || true

chown root:root "/home/$USUARIO/.local/share/flatpak/runtime" 2>/dev/null || true
chmod 755 "/home/$USUARIO/.local/share/flatpak/runtime" 2>/dev/null || true

chown -R "$USUARIO:$USUARIO" "/home/$USUARIO/.cache/flatpak" 2>/dev/null || true
chmod 755 "/home/$USUARIO/.cache/flatpak" 2>/dev/null || true
