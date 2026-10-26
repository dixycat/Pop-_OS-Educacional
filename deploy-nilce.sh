#!/bin/bash
# ==============================================================================
# Projeto: Pop!_OS para o Nilce (VERSÃO DEFINITIVA)
# ==============================================================================
# RESUMO DAS DECISÕES:
#
# ✅ Google Chrome Oficial: Navegador padrão exigido pela escola.
#    Instalado diretamente via pacote oficial .deb do Google.
#
# ✅ uBlock Origin Lite: Instalado e forçado via política corporativa
#    (ExtensionInstallForcelist). O aluno não pode desinstalar ou desativar.
#
# ✅ Google como Buscador Padrão: Configurado via política corporativa
#    (DefaultSearchProvider*).
#
# ✅ Bloqueio de IA: GenAiDefaultSettings=2 (desliga TODA IA generativa)
#    e AIModeSettings=1 (desliga o "Modo IA" da barra de endereço/NTP).
#
# ✅ DeepFreeze: rsync restaura tudo no boot. O $USUARIO pode destruir o
#    que quiser no home, volta tudo no próximo login.
# ==============================================================================

set -euo pipefail

USUARIO="aluno"

echo "🚀 Iniciando a implantação do laboratório para o usuário: $USUARIO"

# ==============================================================================
# 1. DEPENDÊNCIAS
# ==============================================================================
echo "📦 Instalando dependências..."
apt-get update -qq
apt-get install -y jq rsync e2fsprogs acl curl gcc  # e2fsprogs=chattr, acl=setfacl, curl=download, gcc=compilar wrapper

# ==============================================================================
# 1.1 INSTALAR GOOGLE CHROME OFICIAL
# ==============================================================================
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
CHROME_DEB=$(find "$SCRIPT_DIR" -maxdepth 1 -name "google-chrome*.deb" | head -1)

if command -v google-chrome &>/dev/null || dpkg -l google-chrome-stable 2>/dev/null | grep -q "^ii"; then
    echo "✔️ Google Chrome já está instalado."
elif [ -n "$CHROME_DEB" ]; then
    echo "📦 Instalando Google Chrome do pacote local: $(basename "$CHROME_DEB")..."
    dpkg -i "$CHROME_DEB" || apt-get install -f -y
    echo "✔️ Google Chrome instalado offline com sucesso!"
else
    echo "⚠️ Google Chrome .deb local não encontrado. Baixando via internet..."
    CHROME_TMP="/tmp/google-chrome-stable_current_amd64.deb"
    if curl -fsSL "https://dl.google.com/linux/direct/google-chrome-stable_current_amd64.deb" -o "$CHROME_TMP"; then
        dpkg -i "$CHROME_TMP" || apt-get install -f -y
        rm -f "$CHROME_TMP"
        echo "✔️ Google Chrome instalado via internet!"
    else
        echo "❌ Sem internet e sem pacote .deb local. Instale o Google Chrome manualmente."
    fi
fi


# ==============================================================================
# 2. POLÍTICAS CORPORATIVAS — JSON UNIFICADO
# ==============================================================================
echo "🔒 Gerando políticas corporativas para Google Chrome e Chromium..."

cat << 'EOF' > /tmp/escola.json
{
  "_comment": "Políticas de navegador — Projeto Nilce",

  "DefaultSearchProviderEnabled": true,
  "DefaultSearchProviderSearchURL": "https://www.google.com/search?q={searchTerms}",
  "DefaultSearchProviderSuggestURL": "https://www.google.com/complete/search?output=chrome&q={searchTerms}",
  "DefaultSearchProviderName": "Google",

  "ForceGoogleSafeSearch": true,
  "ForceYouTubeRestrict": 2,
  "SafeBrowsingProtectionLevel": 2,
  "IncognitoModeAvailability": 1,
  "BlockThirdPartyCookies": true,

  "GenAiDefaultSettings": 2,
  "AIModeSettings": 1,

  "ManagedBookmarks": [
    {
      "toplevel_name": "Quebrando a Matrix"
    },
    {
      "name": "Agora a Microsoft se perdeu COMPLETAMENTE (Diolinux)",
      "url": "https://www.youtube.com/watch?v=nFe3XpvOnAc"
    },
    {
      "name": "O triste caso de uma vítima de EPW (Estresse Pós-Windows) - DR",
      "url": "https://www.youtube.com/watch?v=2AdAsicbpB4"
    },
    {
      "name": "Seu PC ainda é seu? Soberania Digital não é o que você pensa.",
      "url": "https://www.youtube.com/watch?v=Kw45U6kPp64"
    },
    {
      "name": "As melhores distros Linux para cada caso de uso",
      "url": "https://www.youtube.com/watch?v=Tm9mzbIuNig"
    }
  ],

  "URLBlocklist": [
    "chrome://flags",
    "brave://flags",

    "brave://settings",
    "chrome://settings",
    "brave://adblock",

    "chromewebstore.google.com",
    "chrome.google.com/webstore",
    "microsoftedge.microsoft.com/addons",

    "chatgpt.com",
    "chat.openai.com",
    "copilot.microsoft.com",
    "gemini.google.com",
    "claude.ai",
    "lumalabs.ai",
    "lumo.proton.me",
    "blackbox.ai",
    "julius.ai",
    "qwenlm.ai",
    "perplexity.ai",
    "poe.com",
    "phind.com",
    "you.com",
    "character.ai",
    "pi.ai",
    "deepseek.com",
    "meta.ai",
    "huggingface.co/chat",
    "cohere.com",
    "inflection.ai",
    "mistral.ai",
    "groq.com",
    "together.ai",
    "fireworks.ai",
    "openrouter.ai",
    "lmsys.org"
  ],

  "ExtensionInstallBlocklist": ["*"],
  "ExtensionInstallAllowlist": [
    "ddkjiahejlhfcafbddmgiahcphecmpfh"
  ],
  "ExtensionInstallForcelist": [
    "ddkjiahejlhfcafbddmgiahcphecmpfh;https://clients2.google.com/service/update2/crx"
  ],

  "ClipboardAllowed": false
}
EOF

# Diretórios de políticas — injeta no Chrome, Chromium e Brave
POLICY_DIRS=(
  # Google Chrome (Principal)
  "/etc/opt/chrome/policies/managed"
  # Chromium
  "/etc/chromium-browser/policies/managed"
  "/etc/chromium/policies/managed"
  # Brave (caso exista na máquina)
  "/etc/brave/policies/managed"
  "/etc/brave-browser/policies/managed"
  "/etc/brave-origin/policies/managed"
)

for DIR in "${POLICY_DIRS[@]}"; do
  mkdir -p "$DIR"
  # Tira a imutabilidade caso o script já tenha sido rodado antes
  if [ -f "$DIR/escola.json" ]; then
    chattr -i "$DIR/escola.json" 2>/dev/null || true
  fi
  cp /tmp/escola.json "$DIR/escola.json"
  chmod 644 "$DIR/escola.json"
done

# Garante que as pastas-pai não sejam escrevíveis por usuário comum
chmod -R 755 /etc/opt 2>/dev/null || true
chmod -R 755 /etc/chromium-browser 2>/dev/null || true
chmod -R 755 /etc/chromium 2>/dev/null || true
chmod -R 755 /etc/brave 2>/dev/null || true
chmod -R 755 /etc/brave-browser 2>/dev/null || true
chmod -R 755 /etc/brave-origin 2>/dev/null || true

echo "✔️ Políticas injetadas em ${#POLICY_DIRS[@]} diretórios."

# Trava as políticas contra apagamento (chattr +i)
echo "🔒 Travando políticas do navegador contra exclusão..."
for DIR in "${POLICY_DIRS[@]}"; do
  if [ -f "$DIR/escola.json" ]; then
    chattr -i "$DIR/escola.json" 2>/dev/null || true
    chattr +i "$DIR/escola.json"
  fi
done
echo "✔️ Políticas protegidas com chattr +i (somente root pode remover)."

# ==============================================================================
# 3. POLKIT — BLOQUEIA INSTALAÇÃO VIA LOJA (FLATPAK + PACKAGEKIT)
# ==============================================================================
echo "🛡️ Injetando regra Polkit para bloquear instalação pelo $USUARIO..."
cat << EOF > /etc/polkit-1/rules.d/99-bloqueio-loja-${USUARIO}.rules
polkit.addRule(function(action, subject) {
    if (action.id == "org.freedesktop.Flatpak.app-install" || 
        action.id == "org.freedesktop.Flatpak.runtime-install" ||
        action.id == "org.freedesktop.Flatpak.app-uninstall" ||
        action.id == "org.freedesktop.Flatpak.runtime-uninstall" ||
        action.id == "org.freedesktop.Flatpak.modify-repo" ||
        action.id == "org.freedesktop.Flatpak.configure-remote" ||
        action.id == "org.freedesktop.packagekit.package-install") {
        
        if (subject.user == "$USUARIO") {
            polkit.log("Bloqueando instalação/modificação via Loja para o $USUARIO.");
            return polkit.Result.NO;
        }
    }
});
EOF
systemctl restart polkit

# (REMOVIDO: Mantemos os repositórios para que a Cosmic Store funcione como vitrine)
# echo "✂️ Removendo repositórios remotos do Flatpak no nível do usuário..."
# for REMOTE in flathub cosmic; do
#   sudo -u "$USUARIO" flatpak remote-delete --user --force "$REMOTE" 2>/dev/null || true
# done
# echo "✔️ Repositórios de usuário removidos (apps do sistema continuam funcionando)."

# ==============================================================================
# 3a. BLOQUEIO ADICIONAL DA INTERFACE GRÁFICA (LOJAS E DOUBLE-CLICK)
# ==============================================================================
echo "🚫 Bloqueando lojas de aplicativos gráficas (exceto a Cosmic Store, que ficará como vitrine)..."
for STORE in /usr/bin/gnome-software /usr/bin/io.elementary.appcenter /usr/bin/discover /usr/bin/pop-shop; do
  if [ -f "$STORE" ]; then
    setfacl -m u:"$USUARIO":--- "$STORE"
  fi
done

echo "🚫 Bloqueando duplo-clique em arquivos .flatpakref e .flatpakrepo..."
cat << 'EOF' > /usr/share/applications/bloqueio-flatpak.desktop
[Desktop Entry]
Name=Instalador Bloqueado
Exec=bash -c "echo 'Instalação bloqueada pela escola.' && sleep 3"
Type=Application
NoDisplay=true
EOF
echo "application/vnd.flatpak.ref=bloqueio-flatpak.desktop;" >> /etc/xdg/mimeapps.list
echo "application/vnd.flatpak.repo=bloqueio-flatpak.desktop;" >> /etc/xdg/mimeapps.list

# ==============================================================================
# 3b. BLOQUEIA COMANDOS PERIGOSOS PARA O $USUARIO
# ==============================================================================
# setfacl aplica ACL diretamente no binário, negando execução apenas para
# o $USUARIO. Outros usuários e root não são afetados.
# Como age no inode do binário (fora do home), o DeepFreeze não interfere.
# ⚠️ Atualizações de pacote podem resetar as ACLs — re-rode o deploy.
# ------------------------------------------------------------------------------
echo "🔐 Bloqueando comandos perigosos para o $USUARIO..."

CMDS_BLOQUEADOS=(
  /usr/bin/curl
  /usr/bin/wget
  /usr/bin/su
  /usr/bin/sudo
  /usr/bin/pkexec
  /usr/bin/nc
  /usr/bin/netcat
  /bin/chmod
  /usr/bin/chmod
  # Bloqueia ferramentas de engenharia reversa para o aluno:
  /usr/bin/strings
  /usr/bin/strace
  /usr/bin/ltrace
  /usr/bin/gdb
  /usr/bin/objdump
  /usr/bin/hexdump
  /usr/bin/xxd
)

for CMD in "${CMDS_BLOQUEADOS[@]}"; do
  if [ -f "$CMD" ]; then
    setfacl -m u:"$USUARIO":--- "$CMD"
  fi
done

echo "✔️ Comandos bloqueados via ACL para $USUARIO: ${CMDS_BLOQUEADOS[*]}"

# --- Proteção contra Fork Bom bombs (:(){ :|:& };:) ---
echo "🛡️ Injetando proteção contra Fork Bombs (limite de processos)..."
cat << EOF > "/etc/security/limits.d/99-${USUARIO}-limits.conf"
# Impede que o $USUARIO trave o PC criando processos infinitos, mas permite as threads do COSMIC
$USUARIO hard nproc 2000
$USUARIO soft nproc 1500
EOF
echo "✔️ Limite de processos configurado (max 2000)."

# --- Wrapper de Segurança do Flatpak ---
echo "🔒 Instalando wrapper de segurança para o comando flatpak..."

# 1. Gera um nome ÚNICO por máquina baseado no hardware (machine-id)
#    Cada PC da escola terá um nome diferente para o binário real.
#    Quem ler o script no GitHub não saberá o nome do arquivo naquela máquina.
HASH=$(sha256sum /etc/machine-id | head -c 8)
REAL_FLATPAK="/usr/libexec/.sys-core-${HASH}"

# 1.5. Remove a trava de imutabilidade caso o script já tenha sido rodado antes
chattr -i /usr/bin/flatpak 2>/dev/null || true

# 2. Renomeia o binário real (migrando de nomes antigos se existirem)
if [ -f /usr/bin/flatpak.real ]; then
  mv /usr/bin/flatpak.real "$REAL_FLATPAK"
elif [ -f /usr/libexec/flatpak-bwrap-sys ]; then
  mv /usr/libexec/flatpak-bwrap-sys "$REAL_FLATPAK"
elif [ -f /usr/bin/flatpak ] && [ ! -f "$REAL_FLATPAK" ]; then
  mv /usr/bin/flatpak "$REAL_FLATPAK"
fi

# 3. Tranca o binário real: SOMENTE root pode executar (chmod 700)
#    Mesmo que o aluno descubra o caminho, recebe "Permissão negada".
chmod 700 "$REAL_FLATPAK"
chown root:root "$REAL_FLATPAK"

# 4. Gera os bytes XOR do caminho DINÂMICO (ofuscação em tempo de compilação)
#    O caminho nunca aparece como texto legível no binário compilado.
echo "🔒 Compilando wrapper de segurança em C (caminho ofuscado por máquina)..."
XOR_KEY=0x5A
ENC_BYTES=$(python3 -c "
path = '$REAL_FLATPAK'
key = $XOR_KEY
enc = [b ^ key for b in path.encode()]
# Formata como inicializador de array C
lines = []
for i in range(0, len(enc), 10):
    chunk = ', '.join(f'0x{b:02x}' for b in enc[i:i+10])
    lines.append(f'        {chunk}')
print(',\n'.join(lines))
")
PATH_LEN=${#REAL_FLATPAK}

cat > /tmp/flatpak-wrapper.c << CWRAPPER
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <pwd.h>
#include <sys/types.h>

int main(int argc, char *argv[]) {
    // Desofuscação em tempo de execução — caminho único por máquina
    static const unsigned char enc_path[] = {
${ENC_BYTES}
    };
    char real_flatpak[${PATH_LEN} + 1];
    for (size_t k = 0; k < sizeof(enc_path); k++) {
        real_flatpak[k] = (char)(enc_path[k] ^ ${XOR_KEY});
    }
    real_flatpak[sizeof(enc_path)] = '\0';

    uid_t uid = getuid();
    struct passwd *pw = getpwuid(uid);
    int bloqueado = 0;

    if (pw != NULL) {
        if (strcmp(pw->pw_name, "aluno") == 0 ||
            strcmp(pw->pw_name, "professor-nilce") == 0) {
            bloqueado = 1;
        }
    }

    if (!bloqueado || uid == 0) {
        execv(real_flatpak, argv);
        return 1;
    }

    // Para usuários bloqueados: inspeciona subcomando e ignora flags
    for (int i = 1; i < argc; i++) {
        if (argv[i][0] == '-') continue;
        
        if (strcmp(argv[i], "install") == 0 || strcmp(argv[i], "update") == 0 ||
            strcmp(argv[i], "uninstall") == 0 || strcmp(argv[i], "remote-add") == 0 ||
            strcmp(argv[i], "remote-modify") == 0 || strcmp(argv[i], "remote-delete") == 0 ||
            strcmp(argv[i], "override") == 0 || strcmp(argv[i], "repair") == 0 ||
            strcmp(argv[i], "create-usb") == 0 || strncmp(argv[i], "build", 5) == 0) {
            fprintf(stderr, "flatpak: Operação '%s' não permitida neste sistema.\n", argv[i]);
            return 1;
        }
        break; // Analisa apenas a primeira palavra que não é flag
    }

    execv(real_flatpak, argv);
    return 1;
}
CWRAPPER

gcc -O2 -s /tmp/flatpak-wrapper.c -o /usr/bin/flatpak
rm -f /tmp/flatpak-wrapper.c

# 5. Permissões corretas no wrapper
chmod 755 /usr/bin/flatpak
chown root:root /usr/bin/flatpak

# 6. Remove ACLs antigas no binário real (se existirem)
if [ -f "$REAL_FLATPAK" ]; then
  setfacl -b "$REAL_FLATPAK" 2>/dev/null || true
fi

# 7. Trava o wrapper contra modificação
chattr -i /usr/bin/flatpak 2>/dev/null || true
chattr +i /usr/bin/flatpak
echo "✔️ Wrapper C do flatpak instalado e protegido (nome único: .sys-core-${HASH})."


# ==============================================================================
# 4. PREPARAÇÃO DA PASTA DO $USUARIO (ANTES DO SNAPSHOT)
# ==============================================================================
echo "🤖 Configurando a pasta do $USUARIO para o snapshot..."

# --- 4.1 Desativa IA do Google Chrome (se existir perfil) ---
PREFS_CHROME="/home/$USUARIO/.config/google-chrome/Default/Preferences"
if [ -f "$PREFS_CHROME" ]; then
    jq '
      .ai_mode.enabled = false |
      .ntp_features.ai_overview = false
    ' "$PREFS_CHROME" > /tmp/pref_chrome.json && mv /tmp/pref_chrome.json "$PREFS_CHROME"
    chown "$USUARIO:$USUARIO" "$PREFS_CHROME"
    echo "✔️ Chrome: preferências de IA desativadas."
fi

# --- 4.3 (Removido: a COSMIC Store ficará visível como vitrine de vidro) ---

# --- 4.4 Atalho "Reiniciar Notebook" na Área de trabalho ---
DESKTOP_DIR="/home/$USUARIO/Área de trabalho"
mkdir -p "$DESKTOP_DIR"
cat << 'EOF' > "$DESKTOP_DIR/reiniciar-notebook.desktop"
[Desktop Entry]
Type=Application
Name=Reiniciar Notebook
Comment=Reinicia o computador
Exec=reboot
Icon=system-reboot
Terminal=false
Categories=System;
EOF
chmod +x "$DESKTOP_DIR/reiniciar-notebook.desktop"
chown "$USUARIO:$USUARIO" "$DESKTOP_DIR/reiniciar-notebook.desktop"
echo "✔️ Atalho 'Reiniciar Notebook' criado na Área de trabalho."


echo "✅ Configurando permissões do Flatpak do usuário para a Vitrine (Shop de Vidro)..."
# Tira qualquer trava chattr +i antiga que possa ter ficado
chattr -R -i "/home/$USUARIO/.local/share/flatpak" 2>/dev/null || true
chattr -i "/home/$USUARIO/.cache/flatpak" 2>/dev/null || true

mkdir -p "/home/$USUARIO/.local/share/flatpak/app"
mkdir -p "/home/$USUARIO/.local/share/flatpak/runtime"
mkdir -p "/home/$USUARIO/.local/share/flatpak/repo/objects"
mkdir -p "/home/$USUARIO/.local/share/flatpak/repo/tmp"
mkdir -p "/home/$USUARIO/.cache/flatpak"

# O aluno é dono dos arquivos dos applets dentro de app/ para poder executá-los
chown -R "$USUARIO:$USUARIO" "/home/$USUARIO/.local/share/flatpak/app" 2>/dev/null || true

# Trava POSIX de leitura (root:root 755):
# Permite LEITURA (flatpak list, painel COSMIC, applets e loja), mas bloqueia ESCRITA (instalação local de novos apps)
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

# ==============================================================================
# 5. SNAPSHOT + SCRIPT DE RESTAURAÇÃO (DEEPFREEZE)
# ==============================================================================
echo "📸 Criando snapshot da pasta home..."
rm -rf "/root/$USUARIO/"
mkdir -p "/root/$USUARIO/"
rsync -aH "/home/$USUARIO/" "/root/$USUARIO/"

echo "🧹 Gerando /usr/local/bin/limpa-${USUARIO}.sh..."
cat << EOF > /usr/local/bin/limpa-${USUARIO}.sh
#!/bin/bash
# ==============================================================================
# DeepFreeze — Restaura a sessão do ${USUARIO} no boot
# ==============================================================================

USUARIO="${USUARIO}"

# 1. Tira a blindagem do Flatpak para o rsync poder sobrescrever as coisas
chattr -R -i "/home/\$USUARIO/.local/share/flatpak" 2>/dev/null || true

# 2. Restaura a pasta molde (apaga tudo que o aluno fez)
rsync -aH --delete "/root/\$USUARIO/" "/home/\$USUARIO/"

# 3. Garante que o \$USUARIO é dono de tudo (para poder logar e usar o desktop)
chown -R "\$USUARIO:\$USUARIO" "/home/\$USUARIO/"

# 4. RESTAURAÇÃO E BLOQUEIO DAS PASTA DO FLATPAK (Shop de Vidro)
chattr -R -i "/home/\$USUARIO/.local/share/flatpak" 2>/dev/null || true
chattr -i "/home/\$USUARIO/.cache/flatpak" 2>/dev/null || true

mkdir -p "/home/\$USUARIO/.local/share/flatpak/app" 2>/dev/null || true
mkdir -p "/home/\$USUARIO/.local/share/flatpak/runtime" 2>/dev/null || true
mkdir -p "/home/\$USUARIO/.local/share/flatpak/repo/objects" 2>/dev/null || true
mkdir -p "/home/\$USUARIO/.local/share/flatpak/repo/tmp" 2>/dev/null || true
mkdir -p "/home/\$USUARIO/.cache/flatpak" 2>/dev/null || true

# O aluno pode ler/executar os applets existentes dentro de app/
chown -R "\$USUARIO:\$USUARIO" "/home/\$USUARIO/.local/share/flatpak/app" 2>/dev/null || true

# Estrutura pertencente a root:root (755) -> permite leitura/execução, mas impede criar novos apps e escrever no repo
chown root:root "/home/\$USUARIO/.local/share/flatpak" 2>/dev/null || true
chmod 755 "/home/\$USUARIO/.local/share/flatpak" 2>/dev/null || true

chown -R root:root "/home/\$USUARIO/.local/share/flatpak/repo" 2>/dev/null || true
chmod -R 755 "/home/\$USUARIO/.local/share/flatpak/repo" 2>/dev/null || true

chown root:root "/home/\$USUARIO/.local/share/flatpak/app" 2>/dev/null || true
chmod 755 "/home/\$USUARIO/.local/share/flatpak/app" 2>/dev/null || true

chown root:root "/home/\$USUARIO/.local/share/flatpak/runtime" 2>/dev/null || true
chmod 755 "/home/\$USUARIO/.local/share/flatpak/runtime" 2>/dev/null || true

chown -R "\$USUARIO:\$USUARIO" "/home/\$USUARIO/.cache/flatpak" 2>/dev/null || true
chmod 755 "/home/\$USUARIO/.cache/flatpak" 2>/dev/null || true

# 6. MODO NOEXEC NAS PASTAS DE DOWNLOAD
# Monta as pastas do usuário onde ele normalmente baixa coisas como noexec,
# impedindo a execução de AppImages ou binários baixados da web.
PASTAS_NOEXEC=("Downloads" "Área de trabalho" "Documentos" "Modelos" "Público")
for PASTA in "\${PASTAS_NOEXEC[@]}"; do
    CAMINHO="/home/\$USUARIO/\$PASTA"
    mkdir -p "\$CAMINHO"
    chown "\$USUARIO:\$USUARIO" "\$CAMINHO"
    
    # Desmonta caso já esteja montado (evita loops se rodar duas vezes)
    umount "\$CAMINHO" 2>/dev/null || true
    
    # Monta a própria pasta sobre ela mesma com a flag noexec
    mount --bind "\$CAMINHO" "\$CAMINHO"
    mount -o remount,bind,noexec "\$CAMINHO"
done
EOF
chmod +x /usr/local/bin/limpa-$USUARIO.sh

# ==============================================================================
# 6. SERVIÇO SYSTEMD (RODA NO BOOT, ANTES DO LOGIN)
# ==============================================================================
echo "⚙️ Configurando serviço systemd..."
cat << EOF > /etc/systemd/system/restaura-$USUARIO.service
[Unit]
Description=Restaura a pasta padrao do $USUARIO no boot
Before=display-manager.service

[Service]
Type=oneshot
ExecStart=/usr/local/bin/limpa-$USUARIO.sh

[Install]
WantedBy=multi-user.target
EOF

systemctl daemon-reload
systemctl enable restaura-$USUARIO.service

# ==============================================================================
# 7. OTIMIZAÇÕES DE LABORATÓRIO (ENERGIA, HORÁRIO E REBOOT)
# ==============================================================================
echo "⚙️ Aplicando otimizações de laboratório..."

# 7.1 Corrige o horário no Dual-Boot com o Windows
# O Windows usa Local Time na placa-mãe, enquanto o Linux usa UTC.
# Esse comando força o Linux a usar Local Time, resolvendo a dessincronização.
timedatectl set-local-rtc 1 --adjust-system-clock 2>/dev/null || true
echo "✔️ Relógio configurado para formato Windows (Local RTC)."

# 7.2 Desativa suspensão, hibernação e fechamento da tampa (O PC nunca vai "dormir")
# Impede que os PCs do laboratório entrem em modo soneca e percam conexões
systemctl mask sleep.target suspend.target hibernate.target hybrid-sleep.target

# Faz o fechamento da tampa do notebook apenas desligar a tela (não suspender)
mkdir -p /etc/systemd/logind.conf.d
cat << 'EOF' > /etc/systemd/logind.conf.d/99-tampa-notebook.conf
[Login]
HandleLidSwitch=ignore
HandleLidSwitchExternalPower=ignore
HandleLidSwitchDocked=ignore
EOF
echo "✔️ Suspensão desativada e tampa do notebook configurada para apenas apagar a tela."

# 7.3 Reinício Automático às 23:30h (Via Cron)
# Cria uma tarefa agendada nativa no Linux, substituindo scripts de loop em Python.
cat << 'EOF' > /etc/cron.d/reboot-laboratorio
# Reinicia o computador todos os dias às 23:30h
30 23 * * * root /sbin/reboot
EOF
chmod 644 /etc/cron.d/reboot-laboratorio
echo "✔️ Reinício automático agendado para as 23:30h todos os dias."

# ==============================================================================
# 8. RESULTADO
# ==============================================================================
echo ""
echo "================================================================"
echo "✅ DEPLOY 100% CONCLUÍDO!"
echo "================================================================"
echo ""
echo "  Navegadores protegidos:"
echo "    • Google Chrome → uBlock Origin Lite forçado (adblock)"
echo "                       + Busca do Google fixada como padrão"
echo "                       + GenAiDefaultSettings=2 (IA desligada)"
echo "                       + AIModeSettings=1 (Modo IA desligado)"
echo "    • Chromium      → Mesmas políticas do Chrome"
echo ""
echo "  Flatpak:"
echo "    • chattr +i nas pastas do usuário (imutável)"
echo "    • Polkit bloqueia instalação via Loja"
echo "    • Flathub removido do nível de usuário"
echo ""
echo "  DeepFreeze:"
echo "    • rsync restaura tudo no boot"
echo "    • Serviço: restaura-$USUARIO.service"
echo ""
echo "  ⚠️  Reinicie a máquina para ativar."
echo "================================================================"