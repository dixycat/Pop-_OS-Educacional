# 🎓 Pop!_OS Educacional — Projeto Nilce

Uma solução completa, leve e automatizada para laboratórios de informática escolares, baseada no **Pop!_OS** com ambiente **COSMIC Desktop**. Transforma computadores comuns em estações educacionais blindadas, auto-recuperáveis e prontas para a sala de aula.

---

## 📌 Sumário
1. [📖 Para Leigos (Professores e Gestores Escolares)](#-para-leigos-professores-e-gestores-escolares)
   - [O que este sistema faz?](#o-que-este-sistema-faz)
   - [Principais Benefícios](#principais-benefícios)
2. [⚙️ Para Profissionais de TI e Administradores](#-para-profissionais-de-ti-e-administradores)
   - [Arquitetura Técnica (Filosofia do Linux)](#arquitetura-técnica-filosofia-do-linux)
   - [Camadas de Hardening e Segurança](#camadas-de-hardening-e-segurança)
   - [Políticas Corporativas do Google Chrome](#políticas-corporativas-do-google-chrome)
   - [Geração de Ficha Técnica no Wallpaper](#geração-de-ficha-técnica-no-wallpaper-gerar-sobresh)
3. [📂 Estrutura de Arquivos](#-estrutura-de-arquivos)
4. [🚀 Passo a Passo: Implantação e Clonagem](#-passo-a-passo-implantação-e-clonagem)
5. [📄 Licença](#-licença)

---

## 📖 Para Leigos (Professores e Gestores Escolares)

### O que este sistema faz?
Imagine um laboratório onde os alunos podem usar os computadores à vontade durante a aula — baixar arquivos, alterar o fundo de tela, desconfigurar a barra de tarefas ou fechar janelas por engano — e, **ao reiniciar a máquina, tudo volta perfeitamente para o lugar**, limpo e organizado, como se o computador tivesse acabado de sair da caixa.

O **Projeto Nilce** cria esse "botão mágico de restauração" (conhecido nas empresas como congelamento de sistema ou *Deep Freeze*), sem custo de licença e sem deixar os computadores lentos.

### Principais Benefícios:
* 🛡️ **Imune a Bagunças e Vírus:** Nada do que os alunos fizerem é permanente. Reiniciou o computador, tudo é zerado para o padrão da escola.
* 🚫 **Jogos e Programas Indesejados Bloqueados:** Os alunos não conseguem instalar jogos ou programas de fora.
* 🛑 **Navegação Escolar Segura:**
  * O **Google Chrome** já vem instalado com o bloqueador de anúncios **uBlock Origin Lite** ativado (o aluno não consegue desativar).
  * Pesquisa segura ativada (**SafeSearch**) e modo restrito no **YouTube**.
  * IAs e sites de trapaça (como ChatGPT, Gemini e outros) ficam bloqueados durante a aula.
  * Compatível com a rede e firewalls rígidos da escola.
* 🖥️ **Identificação Fácil das Máquinas:** A própria área de trabalho pode exibir a ficha técnica do computador (modelo do processador, quantidade de memória e espaço em disco), facilitando muito a vida do suporte técnico quando alguém precisa relatar um problema.

---

## ⚙️ Para Profissionais de TI e Administradores

> [!NOTE]
> O Projeto Nilce dispensa softwares proprietários de congelamento em nível de driver (como Faronics Deep Freeze). Ele utiliza recursos nativos do Kernel Linux, `systemd`, `rsync`, permissões POSIX, `chattr`, `setfacl` e políticas corporativas do Chromium.

### Arquitetura Técnica (Filosofia do Linux)

```
[ Boot do Sistema ]
        │
        ▼
[ restaura-aluno.service ]  (systemd oneshot antes do display-manager)
        │
        ├── 1. Tira travas antigas do Flatpak
        ├── 2. rsync -aH --delete /root/aluno/ -> /home/aluno/  (Restaura Molde)
        ├── 3. Trava estrutura POSIX do Flatpak do usuário (755 root:root)
        └── 4. mount -o remount,bind,noexec nas pastas de escrita (Downloads, Desktop, etc.)
        │
        ▼
[ Tela de Login / Autologin COSMIC ]
        │
        ▼
[ Ambiente Aluno Ativo e Hardened ]
        ├── Google Chrome gerenciado (/etc/opt/chrome/policies/managed/escola.json)
        ├── Polkit intercepta instalação via Cosmic Store / PackageKit
        ├── Wrapper C (/usr/bin/flatpak) com chattr +i intercepta CLI
        ├── ACLs bloqueiam: sudo, su, curl, wget, pkexec, chmod
        └── Limits.d bloqueia Fork Bombs (max 2000 processos)
```

---

### Camadas de Hardening e Segurança

#### 1. Sistema "DeepFreeze" Nativo (`rsync` + `systemd`)
* **Snapshot de Referência:** A pasta do usuário aluno configurada é armazenada no cofre seguro do root em `/root/aluno/`.
* **Serviço de Restauração:** O serviço [`restaura-aluno.service`](file:///etc/systemd/system/restaura-aluno.service) roda no boot antes do gestor de tela (`display-manager.service`), executando o script `limpa-aluno.sh` para esmagar qualquer modificação da sessão anterior.
* **Prevenção de Executáveis (`noexec`):** Pastas de escrita do aluno (`Downloads`, `Área de trabalho`, `Documentos`, `Modelos`, `Público`) recebem montagem com a flag `noexec` via `mount --bind`. Isso impede a execução de binários e `AppImages` baixados da internet.

#### 2. Bloqueio de Sideloading e Loja de Apps
* **Polkit:** Regras em `/etc/polkit-1/rules.d/` negam sumariamente ações de `org.freedesktop.Flatpak.*` e `org.freedesktop.packagekit.package-install` para o usuário não-privilegiado.
* **Shop de Vidro:** A loja COSMIC Store permanece funcional como vitrine para exploração, mas tentativas de instalação local são bloqueadas pela permissão `root:root 755` nas subpastas do Flatpak local (`~/.local/share/flatpak`).
* **Wrapper de Flatpak em C e Ofuscação:** O binário original do Flatpak foi isolado e protegido em diretório interno do sistema, sendo invocado apenas através de um wrapper de segurança compilado em C (`/usr/bin/flatpak`) travado com `chattr +i`. O caminho real é desofuscado apenas em memória RAM durante a execução (impedindo inspeção com `strings` ou `objdump`).

#### 3. Restrições de Terminal e ACLs
* O usuário comum não faz parte do grupo `sudo`.
* Comandos perigosos recebem ACL restritiva (`setfacl -m u:$USUARIO:---`):
  `/usr/bin/sudo`, `/usr/bin/su`, `/usr/bin/curl`, `/usr/bin/wget`, `/usr/bin/pkexec`, `/usr/bin/nc`, `/bin/chmod`, além de ferramentas de depuração e engenharia reversa (`strings`, `strace`, `ltrace`, `gdb`, `objdump`, `hexdump`, `xxd`).
* **Proteção contra Fork Bomb:** Regra em `/etc/security/limits.d/` limita o usuário a no máximo 2000 processos, contendo tentativas de sobrecarga do kernel via terminal sem afetar as threads normais do COSMIC Desktop.

---

### Políticas Corporativas do Google Chrome

O arquivo de políticas gerenciadas é injetado em `/etc/opt/chrome/policies/managed/escola.json` e protegido contra exclusão com o atributo de imutabilidade de inode (`chattr +i`):

* **Buscador Padrão:** Fixado obrigatoriamente no Google (`DefaultSearchProviderEnabled: true`).
* **Filtros de Conteúdo:** `ForceGoogleSafeSearch: true` e `ForceYouTubeRestrict: 2`.
* **Extensões:**
  * Bloqueio geral: `"ExtensionInstallBlocklist": ["*"]`.
  * Instalação forçada do **uBlock Origin Lite**:
    ```json
    "ExtensionInstallForcelist": [
      "ddkjiahejlhfcafbddmgiahcphecmpfh;https://clients2.google.com/service/update2/crx"
    ]
    ```
* **Bloqueio de IAs Generativas:**
  * `GenAiDefaultSettings: 2` (desliga ferramentas de IA embutidas no Chrome).
  * `AIModeSettings: 1` (desliga o Modo IA na barra de navegação).
  * `URLBlocklist` ampla cobrindo: ChatGPT, Claude, Gemini, Copilot, Perplexity, DeepSeek, Mistral, HuggingFace Chat, Poe, etc.
* **Rede Rígida:** Não impõe DNS-over-HTTPS (DoH) forçado, respeitando os servidores DNS e firewalls da infraestrutura escolar.

---

### Geração de Ficha Técnica no Wallpaper (`gerar-sobre.sh`)

O script [`gerar-sobre.sh`](file:///home/dixycat17/Documentos/Nilce%20%28Recory%29/gerar-sobre.sh) coleta as especificações reais de hardware e sistema e as renderiza diretamente sobre o template vetorial [`sobre-modelo.svg`](file:///home/dixycat17/Documentos/Nilce%20%28Recory%29/sobre-modelo.svg):

| Marcador | Dado Extraído | Exemplo |
| :--- | :--- | :--- |
| `@@OS@@` | Distribuição e versão | `Pop!_OS 26.04 LTS` |
| `@@DE@@` | Ambiente Desktop | `COSMIC` |
| `@@VERSAO@@` | Versão do COSMIC | `1.11.0` |
| `@@CPU@@` | Processador | `AMD Ryzen 7 PRO 2700U` |
| `@@GPU@@` | Placa de Vídeo | `AMD Radeon Vega 10 Graphics` |
| `@@RAM@@` | Memória RAM Total | `8 GB` |
| `@@DISCO@@` | Tipo e barramento do disco | `SSD NVME` ou `HD SATA` |
| `@@FS@@` | Sistema de arquivos | `Ext4` |
| `@@EO@@` / `@@EL@@` | Espaço em disco ocupado / livre | `140,9 GB` / `83,8 GB` |

A imagem final é compilada em `/usr/share/backgrounds/cosmic/nilce-sobre.png` usando `rsvg-convert`, ficando imune à limpeza do DeepFreeze por estar no diretório global do sistema.

---

## 📂 Estrutura de Arquivos

| Arquivo | Descrição |
| :--- | :--- |
| `deploy-nilce.sh` | Script mestre de deploy: instala dependências, Google Chrome, injeta políticas, Polkit, ACLs, wrapper C e configura o snapshot. |
| `gerar-sobre.sh` | Coleta hardware e gera o wallpaper com a ficha técnica do computador. |
| `sobre-modelo.svg` | Template vetorial com layout e marcadores para o papel de parede. |
| `exportar-modelo.sh` | Compacta o snapshot, políticas e instaladores em um arquivo `.tar.gz` para replicar em outras máquinas via pendrive. |
| `instalar-apps.sh` | Instala aplicativos educacionais Flatpak no nível do sistema (`--system`) e applets de painel COSMIC. |
| `sala-de-aula.sh` | Ajusta resolução de monitores via `cosmic-randr`, tela de login e autologin. |
| `limpa-aluno.sh` | Script de restauração executado a cada inicialização pelo `systemd`. |
| `DOCUMENTACAO_DO_PROJETO.md` | Manual de apoio detalhado para a equipe técnica. |

---

## 🚀 Passo a Passo: Implantação e Clonagem

### 1. Preparando a Máquina Modelo (Máquina-Mãe)
1. Instale o **Pop!_OS** na máquina.
2. Crie o usuário padrão da sala (ex: `aluno`).
3. Entre na conta do aluno e ajuste a aparência:
   * Coloque os applets desejados na barra/painel do COSMIC.
   * Gere e defina o papel de parede:
     ```bash
     sudo bash gerar-sobre.sh
     ```
4. **Sem reiniciar o computador**, abra o terminal como root (`sudo -i`) e execute o deploy:
   ```bash
   sudo bash deploy-nilce.sh
   ```
5. O sistema aplicará todas as travas, instalará o Google Chrome oficial com uBlock Origin Lite e tirará a fotografia oficial do ambiente.

### 2. Exportando para Pendrive (Clonagem Rápida)
Na máquina modelo, gere o pacote de replicação:
```bash
sudo bash exportar-modelo.sh
```
Um arquivo `nilce-modelo-DATA.tar.gz` será gerado. Ele contém a pasta molde do aluno, as configurações do COSMIC, os scripts de deploy e o pacote `.deb` do Chrome.

### 3. Replicando em Novas Máquinas
1. Conecte o pendrive na máquina nova (recém-formatada com Pop!_OS e com o usuário `aluno` já criado).
2. Extraia e execute o instalador:
   ```bash
   tar -xzf nilce-modelo-*.tar.gz
   cd nilce-modelo/
   sudo bash importar-modelo.sh
   ```
3. Reinicie o computador. A máquina estará pronta, travada e idêntica à máquina modelo.

---

## 📄 Licença
Distribuído sob os termos da licença pública aplicável ao projeto escolar. Consulte o arquivo [LICENSE](LICENSE) para mais detalhes.
