#!/bin/bash
# ==============================================================================
# INSTALAR APLICATIVOS EDUCACIONAIS (FLATPAK — NÍVEL SISTEMA)
# ==============================================================================
# Uso: sudo bash instalar-apps.sh
#
# Instala os apps para TODOS os usuários do sistema (--system).
# Assim o usuário 'aluno' pode usar os apps sem precisar instalá-los
# individualmente, e sem precisar de permissão de admin.
#
# Atenção: Esses aplicativos são pesados (vários Gigabytes).

set -euo pipefail

if [ "$EUID" -ne 0 ]; then
  echo "Por favor, rode como root (sudo bash instalar-apps.sh)"
  exit 1
fi

echo "📚 Instalando aplicativos educacionais via Flatpak (nível sistema)..."

# Garante que o flatpak está instalado
apt-get update -qq
apt-get install -y flatpak

# Adiciona os repositórios no NÍVEL DO SISTEMA
echo "📡 Adicionando repositórios no nível do sistema..."
flatpak remote-add --system --if-not-exists flathub https://flathub.org/repo/flathub.flatpakrepo || true
# URL correta do repo COSMIC do Pop!_OS
flatpak remote-add --system --if-not-exists cosmic https://apt.pop-os.org/cosmic/cosmic.flatpakrepo || true

# Apps educacionais do Flathub (instalados para todos os usuários)
# Apps nativos do COSMIC e applets de painel (repositório cosmic + flathub)
APPS_COSMIC=(
  # Apps base COSMIC (System76)
  "dev.edfloreshz.Calculator"
  "dev.edfloreshz.Tasks"
  "dev.edfloreshz.CosmicTweaks"
  "dev.mariinkys.StarryDex"
  "io.github.cosmic_utils.camera"

  # Applets de painel — repositório cosmic
  "io.github.avomar.cosmic-ext-applet-bitrate"           # Bitrate (monitor de rede)
  "com.vintagetechie.CosmicExtAppletCargoWatch"           # Cargo Watch (espaço em disco)
  "com.championpeak87.cosmic-ext-classic-menu"            # Classic Menu (lançador)
  "io.github.cosmic_utils.cosmic-ext-applet-clipboard-manager"  # Clipboard Manager
  "io.github.k33wee.clippy-land"                          # Clippy Land (histórico clipboard)
  "io.github.nwxnw.cosmic-ext-connected"                  # Connected (telefone)
  "fr.clockworks.cosmic-ext-applet-hue"                   # COSMIC Hue (Philips Hue)
  "io.github.petar030.cosmic-pomodoro"                    # Cosmic Pomodoro
  "dev.cappsy.CosmicExtAppletDict"                        # Dictionary
  "dev.cappsy.CosmicExtAppletDrives"                      # Drives (discos montados)
  "io.github.cosmic_utils.cosmic-ext-applet-external-monitor-brightness"  # Monitor externo
  "io.github.nalladev.CosmicExtAppletEyedropper"          # Eyedropper (conta-gotas)
  "io.github.hepp3n.kdeconnect"                           # KDE Connect
  "dev.cappsy.CosmicExtAppletLogoMenu"                    # Logo Menu
  "com.github.MiracleForge.cosmic-ext-marketwatch"        # Marketwatch (bolsa)
  "io.github.cosmic_utils.minimon-applet"                 # Minimon (monitor do sistema)
  "com.github.DiegoMMR.CosmicExtAppletNowPlaying"         # Now Playing (mídia)
  "io.github.AceMythos.cosmic-ext-applet-power-monitor"   # Power Monitor (bateria)
  "dev.DBrox.CosmicPrivacyIndicator"                      # Privacy Indicator
  "com.github.hmrdsmoke.soulless-launcher"                # Soulless Launcher
  "io.github.cosmic_utils.sysinfo-applet"                 # System Monitor (sysinfo)
  "dev.DBrox.CosmicSystemMonitor"                         # System Monitor (configurável)
  "com.vintagetechie.CosmicExtAppletTempest"              # Tempest (clima automático)
  "io.github.cosmic_utils.weather-applet"                 # Weather (clima)
  "io.github.crocodile.cosmic-ext-applet-workspace-icons" # Workspace Icons
  "io.github.TopiCsarno.YapCap"                           # YapCap
)

echo "🪐 Instalando applets COSMIC no perfil do usuário (para que o COSMIC DE os descubra)..."
# O COSMIC DE só escaneia ~/.local/share/flatpak para applets do painel.
# Instalamos --user no aluno para que apareçam nas configurações do painel,
# depois removemos os remotes para bloquear novas instalações.
USUARIO_ALUNO="aluno121"

# Garante que o usuário tem o remote configurado temporariamente
sudo -u "$USUARIO_ALUNO" flatpak remote-add --user --if-not-exists flathub https://flathub.org/repo/flathub.flatpakrepo 2>/dev/null || true
sudo -u "$USUARIO_ALUNO" flatpak remote-add --user --if-not-exists cosmic https://apt.pop-os.org/cosmic/cosmic.flatpakrepo 2>/dev/null || true

for APP in "${APPS_COSMIC[@]}"; do
  # Tenta no repo cosmic primeiro, depois no flathub
  sudo -u "$USUARIO_ALUNO" flatpak install --user -y cosmic "$APP" 2>/dev/null || \
  sudo -u "$USUARIO_ALUNO" flatpak install --user -y flathub "$APP" 2>/dev/null || \
  echo "⚠️ Não encontrado: $APP"
done

# Remove os remotes do usuário após instalar — bloqueia novas instalações
echo "✂️ Removendo remotes do usuário (apps instalados permanecem)..."
sudo -u "$USUARIO_ALUNO" flatpak remote-delete --user --force flathub 2>/dev/null || true
sudo -u "$USUARIO_ALUNO" flatpak remote-delete --user --force cosmic 2>/dev/null || true
echo "✔️ Remotes removidos. Applets instalados e protegidos."

# Apps educacionais pesados continuam no sistema (não precisam aparecer no painel)
echo "📚 Instalando apps educacionais do Flathub (nível sistema)..."
APPS_EDUCACIONAIS=(
  "org.onlyoffice.desktopeditors"
  "org.gottcode.Gottet"
  "org.kde.kalzium"
  "org.sugarlabs.MusicKeyboard"
  "org.kde.gcompris"
  "org.stellarium.Stellarium"
  "io.github.kovzol.geogebra-discovery"
  "org.kde.blinken"
  "org.kde.krita"
  "org.kde.kdenlive"
  "org.dupot.littleadventure"
  "space.gaiasky.GaiaSky"
  "com.visualstudio.code"
)

for APP in "${APPS_EDUCACIONAIS[@]}"; do
  echo "📥 Instalando $APP no sistema..."
  flatpak install --system -y flathub "$APP" || echo "⚠️ Erro ao instalar $APP, continuando..."
done

echo ""
echo "================================================================"
echo "✅ Todos os aplicativos foram processados!"
echo "   Applets COSMIC: visíveis nas configurações do painel do aluno"
echo "   Apps educacionais: disponíveis para todos os usuários"
echo "================================================================"
