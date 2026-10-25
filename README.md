# Pop-_OS-Educacional

sudo flatpak remote-add --system --if-not-exists flathub \
  https://dl.flathub.org/repo/flathub.flatpakrepo
sudo flatpak update --system --appstream flathub
flatpak remote-ls --system flathub | head
