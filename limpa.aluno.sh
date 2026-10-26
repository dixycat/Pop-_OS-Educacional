#!/bin/bash
# 1. Restaura a pasta molde exata (Apaga arquivos baixados e restaura configurações)
rsync -a --delete /root/professor-nilce/ /home/professor-nilce/

# 2. Garante as permissões base para o aluno voltar a usar o sistema
chown -R professor-nilce:professor-nilce /home/professor-nilce/

# --- TRAVA ANTI-SIDELOAD E ANTI-CACHE (FLATPAK) ---
# [FIX v2] chown/chmod sozinhos NAO bastam: no Linux, apagar uma pasta depende
# da permissao da PASTA-MAE, nao da pasta em si. Como "professor-nilce" e dono
# de ~/.local/share e ~/.cache, ele sempre poderia apagar a subpasta "flatpak"
# com um simples "rm -rf" (mesmo ela sendo dona root) e recria-la como dono
# dele, liberando o sideload ate o proximo boot.
#
# A trava correta usa IMUTABILIDADE (chattr +i), que age no proprio inode e
# nao depende de quem e dono da pasta que contem. E seguro aqui porque a
# pasta fica DENTRO do home do aluno e nenhum processo de boot do sistema
# depende dela (diferente das pastas globais /var/lib/flatpak, que NUNCA
# devem receber chattr +i -- foi isso que quebrou o boot da vez passada).

# Bloqueia a instalacao local (--user)
chattr -i /home/professor-nilce/.local/share/flatpak 2>/dev/null || true
rm -rf /home/professor-nilce/.local/share/flatpak
mkdir -p /home/professor-nilce/.local/share/flatpak
chown -R root:root /home/professor-nilce/.local/share/flatpak
chmod -R 755 /home/professor-nilce/.local/share/flatpak
chattr +i /home/professor-nilce/.local/share/flatpak

# Bloqueia o cache (impede o download de chegar a 1%)
chattr -i /home/professor-nilce/.cache/flatpak 2>/dev/null || true
rm -rf /home/professor-nilce/.cache/flatpak
mkdir -p /home/professor-nilce/.cache/flatpak
chown -R root:root /home/professor-nilce/.cache/flatpak
chmod -R 755 /home/professor-nilce/.cache/flatpak
chattr +i /home/professor-nilce/.cache/flatpak