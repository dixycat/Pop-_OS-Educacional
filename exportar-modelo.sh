#!/bin/bash
# ==============================================================================
# Exportar Modelo — Empacota tudo para replicar em outras máquinas
# ==============================================================================
# Uso: sudo bash exportar-modelo.sh
#
# Gera um arquivo .tar.gz que contém:
#   1. O snapshot da pasta home do aluno (de /root/aluno/)
#   2. Os scripts de deploy e restauração
#   3. As políticas de navegador
#
# Leve esse arquivo num pendrive e rode o importar-modelo.sh na outra máquina.
# ==============================================================================

set -euo pipefail

USUARIO="aluno"
EXPORT_DIR="/tmp/nilce-modelo"
EXPORT_FILE="/home/$(logname)/nilce-modelo-$(date +%Y%m%d-%H%M%S).tar.gz"

# Verifica se o deploy já foi rodado
if [ ! -d "/root/$USUARIO" ]; then
    echo "❌ Erro: O snapshot /root/$USUARIO/ não existe."
    echo "   Rode 'sudo bash deploy-nilce.sh' primeiro na máquina modelo."
    exit 1
fi

echo "📦 Empacotando o modelo do laboratório..."

# Limpa exportação anterior
rm -rf "$EXPORT_DIR"
mkdir -p "$EXPORT_DIR"

# 1. Copia o snapshot da home preservando hardlinks (Flatpak)
echo "  → Copiando snapshot da home..."
mkdir -p "$EXPORT_DIR/snapshot-home"
rsync -aH "/root/$USUARIO/" "$EXPORT_DIR/snapshot-home/"

# 2. Copia os scripts principais
echo "  → Copiando scripts..."
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
cp "$SCRIPT_DIR/deploy-nilce.sh" "$EXPORT_DIR/"
[ -f "$SCRIPT_DIR/gerar-sobre.sh" ] && cp "$SCRIPT_DIR/gerar-sobre.sh" "$EXPORT_DIR/"
[ -f "$SCRIPT_DIR/sobre-modelo.svg" ] && cp "$SCRIPT_DIR/sobre-modelo.svg" "$EXPORT_DIR/"
find "$SCRIPT_DIR" -maxdepth 1 -name "google-chrome*.deb" -exec cp {} "$EXPORT_DIR/" \; 2>/dev/null || true

# 3. Copia as políticas já geradas
echo "  → Copiando políticas de navegador..."
if [ -f "/etc/opt/chrome/policies/managed/escola.json" ]; then
    cp "/etc/opt/chrome/policies/managed/escola.json" "$EXPORT_DIR/"
elif [ -f "/etc/brave-origin/policies/managed/escola.json" ]; then
    cp "/etc/brave-origin/policies/managed/escola.json" "$EXPORT_DIR/"
fi

# 4. Gera o script de importação
cat << 'IMPORT_SCRIPT' > "$EXPORT_DIR/importar-modelo.sh"
#!/bin/bash
# ==============================================================================
# Importar Modelo — Aplica o modelo do Nilce em uma máquina nova
# ==============================================================================
# Uso: sudo bash importar-modelo.sh
#
# Pré-requisitos na máquina destino:
#   1. Pop!_OS instalado
#   2. Usuário "$USUARIO" já criado (sem admin)
#   3. Brave Origin já instalado (curl -fsS https://dl.brave.com/install.sh | FLAVOR=origin sh)
#   4. OnlyOffice já instalado (se necessário)
# ==============================================================================

set -euo pipefail

USUARIO="aluno"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

echo "🚀 Importando modelo do laboratório Nilce..."

# Verifica pré-requisitos
if ! id "$USUARIO" &>/dev/null; then
    echo "❌ Erro: Usuário '$USUARIO' não existe nesta máquina."
    echo "   Crie com: sudo useradd -m -s /bin/bash $USUARIO && sudo passwd $USUARIO"
    exit 1
fi

# 1. Instala dependências mínimas
echo "📦 Instalando dependências..."
apt-get update -qq
apt-get install -y rsync e2fsprogs

# 2. Restaura o snapshot da home
echo "📸 Restaurando snapshot da home..."
rsync -aH --delete "$SCRIPT_DIR/snapshot-home/" "/home/$USUARIO/"
chown -R "$USUARIO:$USUARIO" "/home/$USUARIO/"

# 3. Salva o molde em /root/ (para o DeepFreeze)
echo "💾 Salvando molde em /root/$USUARIO/..."
rm -rf "/root/$USUARIO/"
mkdir -p "/root/$USUARIO"
rsync -aH "$SCRIPT_DIR/snapshot-home/" "/root/$USUARIO/"

# 4. Roda o deploy completo (políticas, polkit, systemd, etc.)
echo "⚙️ Aplicando deploy completo..."
bash "$SCRIPT_DIR/deploy-nilce.sh"

echo ""
echo "================================================================"
echo "✅ IMPORTAÇÃO CONCLUÍDA! Reinicie a máquina."
echo "================================================================"
IMPORT_SCRIPT
chmod +x "$EXPORT_DIR/importar-modelo.sh"

# 5. Empacota tudo
echo "📦 Compactando..."
tar -czf "$EXPORT_FILE" -C /tmp nilce-modelo

# Limpa temporários
rm -rf "$EXPORT_DIR"

# Calcula tamanho
SIZE=$(du -h "$EXPORT_FILE" | cut -f1)

echo ""
echo "================================================================"
echo "✅ MODELO EXPORTADO COM SUCESSO!"
echo "================================================================"
echo ""
echo "  Arquivo: $EXPORT_FILE"
echo "  Tamanho: $SIZE"
echo ""
echo "  Para replicar em outra máquina:"
echo "    1. Copie o arquivo para a máquina (pendrive, scp, etc.)"
echo "    2. Na outra máquina:"
echo "       tar -xzf nilce-modelo-*.tar.gz"
echo "       cd nilce-modelo/"
echo "       sudo bash importar-modelo.sh"
echo "================================================================"
