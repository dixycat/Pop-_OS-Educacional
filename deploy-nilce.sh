#!/bin/bash
# ==============================================================================
# Projeto: Pop!_OS para o Nilce  -  VERSÃO REVISADA
# Mudanças principais:
#   - Google liberado (Classroom, contas, Docs...). Só o Modo IA e o Gemini ficam bloqueados.
#   - Sem DNS-over-HTTPS (a rede da escola bloqueia a Cloudflare).
#   - Mesmas regras aplicadas ao Chrome e ao Chromium, além do Brave.
#   - Bloqueio de extensões, DevTools e modo visitante.
#   - COSMIC Store visível para consultar o catálogo; instalações Flatpak bloqueadas.
#   - Leo cortado também no /etc/hosts (URLBlocklist só barra navegação).
#   - Restauração com trava contra molde vazio e pasta do Flatpak imutável.
# Uso: sudo bash deploy-nilce.sh
# ==============================================================================

USUARIO="professor-nilce"
HOME_ALUNO="/home/$USUARIO"
MOLDE="/root/$USUARIO"

if [ "$EUID" -ne 0 ]; then
    echo "❌ Rode com sudo:  sudo bash deploy-nilce.sh"
    exit 1
fi
if ! id "$USUARIO" >/dev/null 2>&1; then
    echo "❌ O usuário $USUARIO não existe."
    exit 1
fi

# Estrutura esperada (pode estar em /opt/nilce, /etc/skel/Nilce ou ~/Nilce):
#   Nilce/Scripts/            deploy-nilce.sh, gerar-sobre.sh, definir-wallpaper-padrao.sh
#   Nilce/                    cosmic-store-nilce.apparmor
#   Nilce/Fotos/              sobre-modelo.svg, wallpapers, créditos
#   Nilce/Apps Educativos/    arquivos .deb para instalação offline
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
if [ "$(basename "$SCRIPT_DIR")" = "Scripts" ]; then
    NILCE_DIR="$(dirname "$SCRIPT_DIR")"
else
    NILCE_DIR="$SCRIPT_DIR"
fi
APPS_DIR="$NILCE_DIR/Apps Educativos"

echo "🚀 Iniciando a implantação do laboratório para o usuário: $USUARIO"
echo "📁 Arquivos do projeto em: $NILCE_DIR"

# ==============================================================================
# 1. DEPENDÊNCIAS
# ==============================================================================
echo "📦 Verificando dependências..."
FALTAM=""
for cmd in jq rsync rsvg-convert apparmor_parser; do
    command -v "$cmd" >/dev/null 2>&1 || FALTAM="$FALTAM $cmd"
done
if [ -n "$FALTAM" ]; then
    echo "   Faltam:$FALTAM. Tentando instalar (precisa de internet)..."
    if ! { apt-get update && apt-get install -y jq rsync librsvg2-bin apparmor; }; then
        echo "❌ Não consegui instalar as dependências. Instale jq, rsync, librsvg2-bin e apparmor"
        echo "   (de preferência dentro da ISO, no chroot do Cubic) e rode de novo."
        exit 1
    fi
else
    echo "✔️ Dependências já presentes (nenhum download necessário)."
fi

# ==============================================================================
# 1.1 APLICATIVOS EDUCACIONAIS (instalação OFFLINE a partir de "Apps Educativos")
# ==============================================================================
if [ -d "$APPS_DIR" ]; then
    echo "📦 Instalando aplicativos de: $APPS_DIR"
    for deb in "$APPS_DIR"/*.deb; do
        [ -f "$deb" ] || continue
        PKG=$(dpkg-deb -f "$deb" Package 2>/dev/null)
        if [ -n "$PKG" ] && dpkg -s "$PKG" >/dev/null 2>&1; then
            echo "✔️ $PKG já instalado, pulando."
            continue
        fi
        if apt-get install -y "$deb"; then
            echo "✔️ Instalado: ${PKG:-$(basename "$deb")}"
        else
            echo "⚠️ Falhou: $(basename "$deb") (dependências ausentes e sem internet?). Continuando."
        fi
    done
else
    echo "ℹ️ Pasta de aplicativos não encontrada ($APPS_DIR). Pulando."
fi

# ==============================================================================
# 2. POLÍTICAS CORPORATIVAS (BRAVE + CHROME + CHROMIUM)
# ==============================================================================
echo "📜 Montando as políticas dos navegadores..."

POL_COMUM=$(cat << 'EOF_COMUM'
{
  "ForceGoogleSafeSearch": true,
  "ForceYouTubeRestrict": 2,
  "SafeBrowsingProtectionLevel": 2,
  "IncognitoModeAvailability": 1,
  "BrowserGuestModeEnabled": false,
  "BrowserAddPersonEnabled": false,
  "DeveloperToolsAvailability": 2,
  "ExtensionInstallBlocklist": ["*"],
  "ExtensionInstallAllowlist": ["ddkjiahejlhfcafbddmgiahcphecmpfh"],
  "ExtensionInstallForcelist": [
    "ddkjiahejlhfcafbddmgiahcphecmpfh;https://clients2.google.com/service/update2/crx"
  ],
  "ManagedBookmarks": [
    { "toplevel_name": "Quebrando a Matrix" },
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
    "chrome://settings",
    "chrome://extensions",
    "brave://flags",
    "brave://settings",
    "brave://extensions",
    "brave://adblock",
    "brave://sync",
    "search.brave.com/ask",
    "search.brave.com/settings",
    "ai-chat.brave.com",
    "leo.brave.com",
    "google.com/search?udm=50",
    "google.com.br/search?udm=50",
    "gemini.google.com",
    "aistudio.google.com",
    "notebooklm.google.com",
    "labs.google",
    "chatgpt.com",
    "chat.openai.com",
    "copilot.microsoft.com",
    "claude.ai",
    "perplexity.ai",
    "poe.com",
    "phind.com",
    "you.com",
    "character.ai",
    "pi.ai",
    "lumalabs.ai",
    "lumo.proton.me",
    "blackbox.ai",
    "julius.ai",
    "qwenlm.ai",
    "chat.qwen.ai",
    "duck.ai",
    "deepseek.com",
    "grok.com",
    "meta.ai",
    "chat.mistral.ai",
    "kimi.com",
    "huggingface.co/chat"
  ]
}
EOF_COMUM
)

if ! echo "$POL_COMUM" | jq empty 2>/dev/null; then
    echo "❌ JSON de políticas inválido. Abortando antes de gravar qualquer coisa."
    exit 1
fi

# Extras só do Brave (busca padrão = Brave, sem Leo/Rewards/Wallet/VPN/Tor)
POL_BRAVE=$(echo "$POL_COMUM" | jq '. + {
  "BraveAIChatEnabled": false,
  "BraveRewardsDisabled": true,
  "BraveWalletDisabled": true,
  "BraveVPNDisabled": true,
  "TorDisabled": true,
  "DefaultSearchProviderEnabled": true,
  "DefaultSearchProviderName": "Brave",
  "DefaultSearchProviderSearchURL": "https://search.brave.com/search?q={searchTerms}"
}')

# Extras só do Chrome/Chromium (Google na versão "Web", sem resumos de IA)
POL_CHROME=$(echo "$POL_COMUM" | jq '. + {
  "DefaultSearchProviderEnabled": true,
  "DefaultSearchProviderName": "Google (Web)",
  "DefaultSearchProviderSearchURL": "https://www.google.com/search?q={searchTerms}&udm=14"
}')

instalar_politica() {
    # $1 = conteúdo JSON, $2 = pasta de destino
    install -d -m 755 "$2"
    printf '%s\n' "$1" > "$2/escola.json"
    chmod 644 "$2/escola.json"
}

for d in /etc/brave/policies/managed \
         /etc/brave-browser/policies/managed \
         /etc/opt/brave.com/brave/policies/managed \
         /etc/brave-origin/policies/managed; do
    instalar_politica "$POL_BRAVE" "$d"
done

for d in /etc/opt/chrome/policies/managed \
         /etc/chromium/policies/managed; do
    instalar_politica "$POL_CHROME" "$d"
done
echo "✔️ Políticas instaladas."

# ==============================================================================
# 2.1 CORTANDO O BACKEND DO LEO NA REDE (a URLBlocklist só barra navegação)
# ==============================================================================
if ! grep -q "# Projeto Nilce - Leo" /etc/hosts; then
    cat >> /etc/hosts << 'EOF_HOSTS'

# Projeto Nilce - Leo
0.0.0.0 ai-chat.brave.com
0.0.0.0 leo.brave.com
0.0.0.0 ai-chat.bsg.brave.com
EOF_HOSTS
    echo "✔️ Backend do Leo bloqueado no /etc/hosts."
fi

# ==============================================================================
# 3. POLKIT E FLATPAK
# ==============================================================================
echo "🛡️ Injetando regra Polkit exclusiva para o aluno..."
rm -f /etc/polkit-1/rules.d/99-bloqueio-loja-aluno.rules
cat << EOF_POLKIT > /etc/polkit-1/rules.d/00-bloqueio-loja-aluno.rules
polkit.addRule(function(action, subject) {
    if (subject.user == "$USUARIO" &&
        (action.id.indexOf("org.freedesktop.Flatpak.") == 0 ||
         action.id.indexOf("org.freedesktop.packagekit.") == 0)) {
        return polkit.Result.NO;
    }
});
EOF_POLKIT
chmod 644 /etc/polkit-1/rules.d/00-bloqueio-loja-aluno.rules
systemctl try-restart polkit 2>/dev/null || true

echo "📚 Configurando o catálogo Flathub para consulta na COSMIC Store..."
if command -v flatpak >/dev/null 2>&1; then
    if flatpak remote-add --system --if-not-exists flathub \
        https://dl.flathub.org/repo/flathub.flatpakrepo; then
        echo "✔️ Remoto Flathub disponível para consulta."
        if flatpak update --system --appstream flathub; then
            echo "✔️ Catálogo AppStream do Flathub atualizado para a COSMIC Store."
        else
            echo "⚠️ Flathub foi configurado, mas não consegui baixar o catálogo AppStream. Verifique a conexão e rode: sudo flatpak update --system --appstream flathub"
        fi
        if ! flatpak remote-ls --system flathub >/dev/null; then
            echo "⚠️ O remoto Flathub não está acessível; a COSMIC Store pode não listar seus aplicativos."
        fi
    else
        echo "⚠️ Não foi possível configurar o Flathub. A lista de aplicativos pode ficar vazia."
    fi
else
    echo "⚠️ Flatpak não está instalado. A COSMIC Store não poderá listar aplicativos Flatpak."
fi

echo "🔒 Bloqueando instalações Flatpak iniciadas pela COSMIC Store..."
APPARMOR_SRC="$NILCE_DIR/cosmic-store-nilce.apparmor"
APPARMOR_DST="/etc/apparmor.d/cosmic-store-nilce"
if [ ! -f "$APPARMOR_SRC" ] && [ -f "$SCRIPT_DIR/cosmic-store-nilce.apparmor" ]; then
    APPARMOR_SRC="$SCRIPT_DIR/cosmic-store-nilce.apparmor"
fi
if [ -f "$APPARMOR_SRC" ]; then
    install -m 644 "$APPARMOR_SRC" "$APPARMOR_DST"
elif [ ! -f "$APPARMOR_DST" ]; then
    echo "❌ Perfil AppArmor não encontrado: $APPARMOR_SRC. Instalação pela COSMIC Store não foi bloqueada."
    exit 1
fi
if ! systemctl enable --now apparmor.service; then
    echo "❌ Não foi possível iniciar o AppArmor. A COSMIC Store não foi protegida."
    exit 1
fi
if ! apparmor_parser -r "$APPARMOR_DST"; then
    echo "❌ Não foi possível carregar o perfil AppArmor. A COSMIC Store não foi protegida."
    exit 1
fi
echo "✔️ COSMIC Store pode consultar o catálogo, mas gravações na instalação Flatpak do aluno são negadas."

# ==============================================================================
# 4. PREPARAÇÃO DA PASTA DO ALUNO
# ==============================================================================
echo "🤖 Ajustando a pasta do aluno..."

# 4.1 Ajustes extras no Preferences do Brave (best-effort: a política já cobre o Leo)
FILTROS=$'google.com##.sge-container\ngoogle.com##div:has-text(Modo IA)\nwww.youtube.com##ytd-rich-shelf-renderer.ytd-rich-grid-renderer\nwww.youtube.com##ytd-reel-shelf-renderer\nsearch.brave.com##.summary-box-container\nsearch.brave.com##.ai-answer\nsearch.brave.com##.summarizer-container'

ACHOU_PREFS=0
for PREFS in "$HOME_ALUNO/.config/BraveSoftware/Brave-Origin/Default/Preferences" \
             "$HOME_ALUNO/.config/BraveSoftware/Brave-Browser/Default/Preferences"; do
    if [ -f "$PREFS" ]; then
        if jq --arg f "$FILTROS" '
              .brave.leo.enabled = false
            | .brave.leo.show_icon_in_omnibox = false
            | .brave.leo.show_icon_in_sidebar = false
            | .brave.leo.show_context_menu_item = false
            | .brave.ad_block.custom_filters = $f' "$PREFS" > "$PREFS.tmp"; then
            mv "$PREFS.tmp" "$PREFS"
            chown "$USUARIO:$USUARIO" "$PREFS"
            ACHOU_PREFS=1
            echo "✔️ Preferences ajustado: $PREFS"
        else
            rm -f "$PREFS.tmp"
            echo "⚠️ Não consegui editar $PREFS (mantido como estava)."
        fi
    fi
done
[ "$ACHOU_PREFS" -eq 0 ] && echo "⚠️ Preferences do Brave não encontrado. Abra o Brave uma vez com o usuário $USUARIO e rode de novo se quiser esse ajuste."

# 4.2 Mantém a COSMIC Store visível para consulta dos aplicativos
LOJA_SRC="/usr/share/applications/com.system76.CosmicStore.desktop"
LOJA_DST="$HOME_ALUNO/.local/share/applications/com.system76.CosmicStore.desktop"
if [ -f "$LOJA_DST" ] && grep -q '^NoDisplay=true$' "$LOJA_DST"; then
    rm -f "$LOJA_DST"
    echo "✔️ Sobreposição que escondia a COSMIC Store removida."
fi
if [ -f "$LOJA_SRC" ]; then
    echo "✔️ COSMIC Store permanece visível no menu."
else
    echo "⚠️ Aplicativo da COSMIC Store não encontrado em $LOJA_SRC."
fi

# 4.3 Wallpaper com as informações do computador
# Gerado AQUI, com os dados desta máquina (por isso o deploy precisa rodar em cada PC).
# Coloque na mesma pasta do deploy: gerar-sobre.sh, definir-wallpaper-padrao.sh
# e sobre-modelo.svg (o modelo feito no VectorCraft, com os marcadores @@OS@@ etc.).
echo "🖼️ Gerando o wallpaper com as informações do computador..."

if [ "$SCRIPT_DIR" != "/usr/local/bin" ]; then
    for f in gerar-sobre.sh definir-wallpaper-padrao.sh; do
        [ -f "$SCRIPT_DIR/$f" ] && install -m 755 "$SCRIPT_DIR/$f" "/usr/local/bin/$f"
    done
fi
for modelo in "$NILCE_DIR/Fotos/sobre-modelo.svg" "$SCRIPT_DIR/sobre-modelo.svg"; do
    if [ -f "$modelo" ]; then
        install -D -m 644 "$modelo" /usr/share/nilce/sobre-modelo.svg
        break
    fi
done

SOBRE_PNG="nilce-sobre.png"
if [ -x /usr/local/bin/gerar-sobre.sh ] && [ -x /usr/local/bin/definir-wallpaper-padrao.sh ] \
   && [ -f /usr/share/nilce/sobre-modelo.svg ]; then
    install -d -m 755 /usr/share/backgrounds/cosmic
    if /usr/local/bin/gerar-sobre.sh /usr/share/nilce/sobre-modelo.svg "/usr/share/backgrounds/cosmic/$SOBRE_PNG"; then
        /usr/local/bin/definir-wallpaper-padrao.sh "$SOBRE_PNG"
    else
        echo "⚠️ Não consegui gerar o wallpaper com as informações. Nada foi alterado no papel de parede."
    fi
else
    echo "⚠️ Faltam gerar-sobre.sh, definir-wallpaper-padrao.sh ou sobre-modelo.svg. Wallpaper não alterado."
fi

# ==============================================================================
# 5. MOLDE (SNAPSHOT) E SCRIPT DE RESTAURAÇÃO (DEEPFREEZE)
# ==============================================================================
echo "🧹 Criando os scripts de molde e restauração..."

# 5.1 Atualizador do molde (pode ser rodado de novo depois de personalizar o perfil)
cat << 'EOF_MOLDE' | sed "s/__USUARIO__/$USUARIO/g" > /usr/local/bin/atualizar-molde-aluno.sh
#!/bin/bash
USUARIO="__USUARIO__"
HOME_ALUNO="/home/$USUARIO"
MOLDE="/root/$USUARIO"

if [ "$EUID" -ne 0 ]; then echo "Rode com sudo."; exit 1; fi
if pgrep -u "$USUARIO" >/dev/null 2>&1; then
    echo "⚠️ $USUARIO tem processos em execução. O ideal é fazer logout dele antes de tirar o molde."
fi

mkdir -p "$MOLDE"
rsync -a --delete \
    --exclude='.local/share/flatpak' \
    --exclude='.cache' \
    --exclude='Nilce/Apps Educativos' \
    "$HOME_ALUNO"/ "$MOLDE"/
echo "📸 Molde atualizado em $MOLDE"
EOF_MOLDE
chmod 755 /usr/local/bin/atualizar-molde-aluno.sh

# 5.2 Script de restauração (roda a cada boot)
cat << 'EOF_LIMPA' | sed "s/__USUARIO__/$USUARIO/g" > /usr/local/bin/limpa-aluno.sh
#!/bin/bash
USUARIO="__USUARIO__"
HOME_ALUNO="/home/$USUARIO"
MOLDE="/root/$USUARIO"

# Trava: molde ausente ou vazio NÃO pode apagar a home do aluno
if [ -z "$(ls -A "$MOLDE" 2>/dev/null)" ]; then
    logger "limpa-aluno: molde ausente ou vazio, restauração abortada"
    exit 1
fi
id "$USUARIO" >/dev/null 2>&1 || exit 1

# Libera as pastas travadas do boot anterior
chattr -i "$HOME_ALUNO/.local/share/flatpak" "$HOME_ALUNO/.cache/flatpak" 2>/dev/null

# 1. Restaura a home exatamente como o molde, já com o dono correto (uma passada só)
rsync -a --delete --chown="$USUARIO:$USUARIO" "$MOLDE"/ "$HOME_ALUNO"/

# A configuração de wallpaper do molde pode sobrescrever a configuração
# aplicada durante a implantação. Regera os dados desta máquina e reaplica
# o wallpaper antes do display manager iniciar.
if [ -x /usr/local/bin/gerar-sobre.sh ] \
   && [ -x /usr/local/bin/definir-wallpaper-padrao.sh ] \
   && [ -f /usr/share/nilce/sobre-modelo.svg ] \
   && command -v rsvg-convert >/dev/null 2>&1; then
    if /usr/local/bin/gerar-sobre.sh \
        /usr/share/nilce/sobre-modelo.svg \
        /usr/share/backgrounds/cosmic/nilce-sobre.png \
       && /usr/local/bin/definir-wallpaper-padrao.sh nilce-sobre.png; then
        logger "limpa-aluno: wallpaper sobre-sistema aplicado"
    else
        logger "limpa-aluno: falha ao gerar/aplicar wallpaper sobre-sistema"
    fi
else
    logger "limpa-aluno: gerador/modelo/renderizador do wallpaper indisponível"
fi

# 3. Trava anti-instalação (Flatpak do usuário)
for d in ".local/share/flatpak" ".cache/flatpak"; do
    PAI="$(dirname "$HOME_ALUNO/$d")"
    mkdir -p "$PAI"
    chown "$USUARIO:$USUARIO" "$HOME_ALUNO/.local" "$HOME_ALUNO/.local/share" "$HOME_ALUNO/.cache" 2>/dev/null
    rm -rf "$HOME_ALUNO/$d"
    mkdir -p "$HOME_ALUNO/$d"
    chown root:root "$HOME_ALUNO/$d"
    chmod 755 "$HOME_ALUNO/$d"
    chattr +i "$HOME_ALUNO/$d" 2>/dev/null || true
done
EOF_LIMPA
chmod 755 /usr/local/bin/limpa-aluno.sh

# 5.3 Tira o primeiro molde agora
/usr/local/bin/atualizar-molde-aluno.sh

# ==============================================================================
# 6. SERVIÇO DE BOOT
# ==============================================================================
echo "⚙️ Configurando o serviço systemd..."
cat << 'EOF_SERVICE' > /etc/systemd/system/restaura-aluno.service
[Unit]
Description=Restaura a pasta padrao do aluno no boot
After=local-fs.target
Before=display-manager.service cosmic-greeter.service greetd.service

[Service]
Type=oneshot
ExecStart=/usr/local/bin/limpa-aluno.sh
RemainAfterExit=yes
TimeoutStartSec=300

[Install]
WantedBy=multi-user.target
EOF_SERVICE

systemctl daemon-reload
systemctl enable restaura-aluno.service

# ==============================================================================
# 7. LOGIN AUTOMÁTICO (pula a tela de login e entra direto no $USUARIO)
# ==============================================================================
echo "🔑 Configurando o login automático para $USUARIO..."

GREETD_CONF="/etc/greetd/cosmic-greeter.toml"

if [ ! -f "$GREETD_CONF" ] || ! command -v start-cosmic >/dev/null 2>&1; then
    echo "⚠️ cosmic-greeter/start-cosmic não encontrados. Login automático NÃO configurado (nada foi alterado)."
else
    # Backup do original (só na primeira vez)
    [ -f "$GREETD_CONF.bak-nilce" ] || cp -a "$GREETD_CONF" "$GREETD_CONF.bak-nilce"

    # Remove um [initial_session] antigo (se houver) e acrescenta o novo
    TMP_CONF=$(mktemp)
    awk '
        /^\[initial_session\]/ { skip=1; next }
        /^\[/                  { skip=0 }
        !skip                  { print }
    ' "$GREETD_CONF" > "$TMP_CONF"

    cat >> "$TMP_CONF" << EOF_AUTOLOGIN

[initial_session]
command = "start-cosmic"
user = "$USUARIO"
EOF_AUTOLOGIN

    cat "$TMP_CONF" > "$GREETD_CONF"
    rm -f "$TMP_CONF"

    # Atalho para desfazer (também funciona a partir de um terminal TTY: Ctrl+Alt+F3)
    cat << 'EOF_UNDO' > /usr/local/bin/desfazer-autologin.sh
#!/bin/bash
[ "$EUID" -eq 0 ] || { echo "Rode com sudo."; exit 1; }
CONF="/etc/greetd/cosmic-greeter.toml"
if [ -f "$CONF.bak-nilce" ]; then
    cp -a "$CONF.bak-nilce" "$CONF" && echo "✅ Login automático desfeito. Reinicie."
else
    echo "❌ Backup não encontrado em $CONF.bak-nilce"
fi
EOF_UNDO
    chmod 755 /usr/local/bin/desfazer-autologin.sh
    echo "✔️ Login automático configurado. Para desfazer: sudo /usr/local/bin/desfazer-autologin.sh"
fi

# ==============================================================================
# 8. RESTRIÇÕES DE LINHA DE COMANDO PARA O ALUNO
# ==============================================================================
echo "🔒 Aplicando restrições de linha de comando para $USUARIO..."

BLOQUEAR_TERMINAL="sim"     # "sim" restringe também o terminal; "nao" restringe só curl e wget

# 8.0 Aviso importante: se o aluno está no grupo sudo, nada abaixo adianta
if id -nG "$USUARIO" | tr ' ' '\n' | grep -qxE 'sudo|admin|wheel'; then
    echo "⚠️⚠️ $USUARIO está no grupo sudo: ele pode contornar TODAS as restrições com sudo."
    echo "   Antes, confirme que existe outro usuário admin. Depois rode:  sudo gpasswd -d $USUARIO sudo"
fi

# 8.1 Só root e o grupo sudo executam estes binários.
#     O dpkg-statoverride mantém a regra mesmo depois de atualizações do pacote.
LISTA="curl wget"
[ "$BLOQUEAR_TERMINAL" = "sim" ] && LISTA="$LISTA cosmic-term xterm uxterm"

LISTA_ARQ="/etc/nilce-restricoes.list"
for nome in $LISTA; do
    caminho=$(command -v "$nome" 2>/dev/null) || continue
    caminho=$(readlink -f "$caminho")
    [ -f "$caminho" ] || continue
    if ! dpkg-statoverride --list "$caminho" >/dev/null 2>&1; then
        if dpkg-statoverride --update --add root sudo 750 "$caminho"; then
            echo "$caminho" >> "$LISTA_ARQ"
            echo "✔️ Restringido ao grupo sudo: $caminho"
        fi
    fi
done

# 8.2 Limite de tarefas (threads/processos) do aluno: contém fork bomb sem derrubar a máquina.
#     3000 é folgado para um navegador com várias abas.
UID_ALUNO=$(id -u "$USUARIO")
install -d "/etc/systemd/system/user-${UID_ALUNO}.slice.d"
cat > "/etc/systemd/system/user-${UID_ALUNO}.slice.d/50-nilce.conf" << EOF_SLICE
[Slice]
TasksMax=3000
EOF_SLICE
systemctl daemon-reload

# 8.3 Script para desfazer tudo isto
cat << 'EOF_UNDO2' > /usr/local/bin/desfazer-restricoes-terminal.sh
#!/bin/bash
[ "$EUID" -eq 0 ] || { echo "Rode com sudo."; exit 1; }
LISTA=/etc/nilce-restricoes.list
if [ -f "$LISTA" ]; then
    while read -r b; do
        [ -n "$b" ] || continue
        dpkg-statoverride --remove "$b" 2>/dev/null
        chmod 755 "$b" 2>/dev/null
    done < "$LISTA"
    rm -f "$LISTA"
fi
rm -f /etc/systemd/system/user-*.slice.d/50-nilce.conf
systemctl daemon-reload
echo "✅ Restrições removidas."
EOF_UNDO2
chmod 755 /usr/local/bin/desfazer-restricoes-terminal.sh
echo "   Para desfazer: sudo /usr/local/bin/desfazer-restricoes-terminal.sh"

echo "================================================================"
echo "✅ DEPLOY CONCLUÍDO."
echo ""
echo "Antes de reiniciar:"
echo "  1. Entre como $USUARIO, abra o Brave e o Chrome uma vez e ajuste o papel de parede."
echo "  2. Faça logout e, como admin, rode:  sudo /usr/local/bin/atualizar-molde-aluno.sh"
echo "     (assim o molde já nasce com o perfil pronto)"
echo "  3. Reinicie e confira em brave://policy e chrome://policy."
echo "  4. O PC vai entrar direto no $USUARIO. Para entrar como admin: faça logout"
echo "     e a tela de login aparece. Para desfazer o login automático:"
echo "     sudo /usr/local/bin/desfazer-autologin.sh"
echo "================================================================"