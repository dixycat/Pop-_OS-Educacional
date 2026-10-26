# Projeto Nilce: Laboratório Linux (Pop!_OS)
**Guia para Profissionais de TI (Foco em usuários vindos do Windows)**

Este documento explica como funciona a arquitetura do laboratório "Sala do Futuro", que utiliza o **Pop!_OS COSMIC** configurado com um sistema de congelamento estilo *DeepFreeze*, políticas de segurança corporativas e restrições para os alunos.

---

## 1. Visão Geral (A Filosofia do Linux)

No Windows, estamos acostumados a usar softwares de terceiros (como o DeepFreeze da Faronics) para travar o computador. No Linux, **nós usamos a própria arquitetura do sistema operacional** para fazer isso de graça e de forma mais segura.

O coração do projeto é a separação de usuários:
* **`root` (Administrador/TI):** Tem acesso total ao sistema.
* **`professor-nilce` (Usuário Padrão/Aluno):** É o usuário que os alunos vão utilizar. Ele **não tem permissão de administrador** (não está no grupo `sudo`). Portanto, ele *não consegue* alterar arquivos do sistema, desinstalar programas globais ou quebrar o Linux.

> [!TIP]
> **A regra de ouro:** Se o aluno não é administrador, o máximo que ele consegue estragar são os próprios arquivos dele (a Área de Trabalho, os downloads e o histórico do navegador). E é aí que entra o nosso "DeepFreeze".

---

## 2. Como funciona o nosso "DeepFreeze"

No Windows, o DeepFreeze intercepta as gravações no disco (driver-level). No Projeto Nilce, fazemos algo muito mais simples e robusto chamado **Restauração de Snapshot**.

1. Quando você roda o `deploy-nilce.sh`, o script configura a conta do `professor-nilce` para ficar perfeita (papel de parede, atalhos, navegador bloqueado).
2. Em seguida, ele tira uma "fotografia" (copia) da pasta inteira do professor e guarda em um cofre seguro: a pasta do Administrador (`/root/professor-nilce`). O aluno não tem acesso lá.
3. Criamos um serviço chamado `restaura-aluno.service` que roda **toda vez que o computador liga**, antes mesmo da tela de login aparecer.
4. Esse serviço pega aquela "fotografia" intacta no cofre e **esmaga/substitui** qualquer coisa que o aluno tenha feito na sessão anterior usando a ferramenta `rsync`.

Resultado: O computador volta ao estado original a cada reinicialização, apagando vírus, arquivos baixados, histórico e bagunças.

---

## 3. O Arsenal de Scripts

Você tem 4 arquivos principais na pasta `Nilce/`. Aqui está o que cada um faz:

### ⚙️ `deploy-nilce.sh` (O Cérebro)
Este é o script principal. Você só roda ele **uma vez** (como root) ao preparar uma máquina nova. Ele faz a mágica acontecer:
* Instala o navegador Brave Origin (sem IA).
* Injeta bloqueios corporativos em todos os navegadores (bloqueia o ChatGPT, impede instalação de extensões na Chrome Web Store, bloqueia o "Copiar e Colar" a força).
* Bloqueia a loja de aplicativos (COSMIC Store) usando regras de `Polkit`.
* Bloqueia comandos perigosos de terminal (`sudo`, `curl`, `su`) usando `ACL` (Access Control Lists).
* Configura as otimizações de energia (ver seção 5).
* Tira o Snapshot para o DeepFreeze.

### 📚 `instalar-apps.sh` (A Loja de Apps)
Os aplicativos da escola (Kdenlive, Krita, Stellarium, VS Code) são pesados e em formato **Flatpak**. 
Como baixar Gigabytes de dados em 30 computadores ao mesmo tempo derrubaria a internet da escola, separamos esse script. Você roda ele para instalar os softwares na "máquina-mãe" antes de clonar os PCs.

### 🖥️ `sala-de-aula.sh` (Aparência)
Configura a resolução correta dos monitores e o papel de parede. O `deploy-nilce.sh` já chama esse script automaticamente.

### 📦 `exportar-modelo.sh` (O Clonador)
Se você não quiser usar o Cubic (criador de ISO) e preferir clonar via pendrive: esse script pega tudo que o `deploy-nilce.sh` fez, compacta em um único arquivo `.tar.gz` e gera um "instalador". Você espeta o pendrive no PC novo, roda o instalador e ele fica idêntico à máquina-mãe em segundos.

---

## 4. Travas de Segurança Anti-Aluno

Os alunos de hoje são espertos, então o laboratório tem múltiplas camadas de proteção:

> [!WARNING]
> **A Loja de Apps e o Flatpak**
> No Linux, o Flatpak permite que um usuário comum instale apps apenas para ele mesmo (sideloading) sem precisar de senha de administrador. Para impedir que os alunos instalem jogos:
> 1. O script usa `chattr +i` (Imutabilidade de Inode) na pasta de instalação do Flatpak do aluno. Isso significa que a pasta vira uma pedra: nem o próprio dono da pasta consegue gravar nada nela, impedindo a instalação de jogos.
> 2. Regras de Polkit interceptam qualquer tentativa de usar a loja gráfica (COSMIC Store).

> [!CAUTION]
> **O "Fork Bomb" (Bomb Troll)**
> Um aluno maldoso pode abrir o terminal e digitar `:(){ :|:& };:`. Isso cria processos infinitos até o PC travar e a tela congelar (DDoS local). O nosso laboratório está imune a isso: o script cria uma regra em `/etc/security/limits.d/` que diz ao Kernel do Linux: *"O usuário professor-nilce só pode abrir no máximo 350 processos simultâneos"*. Se ele tentar o ataque, o Linux bloqueia na mesma hora.

---

## 5. Otimizações de Laboratório

O script também resolve problemas clássicos de infraestrutura:

* **Relógio do Windows (Dual-Boot):** O Windows lê a placa-mãe como Horário Local, o Linux lê como UTC (Universal). Ao reiniciar de um pro outro, o relógio ficava errado. O script força o Linux a usar o Horário Local (`timedatectl set-local-rtc 1`).
* **Suspensão:** Máquinas de laboratório não podem hibernar ou suspender, senão perdem conexão de rede. O script "mascara" (desativa) o `sleep.target` no `systemd`.
* **Tampa do Notebook:** Alteramos o `logind.conf` para que, ao fechar a tampa, o sistema **apenas desligue o brilho da tela**, mas continue rodando tudo normalmente.
* **Reboot Automático:** Às 23:30h, todos os dias, o `Cron` (agendador nativo do Linux, que não consome memória extra como um script Python) dispara o comando de reiniciar. 

---

## 6. Passo a Passo: Como preparar uma máquina nova

Se você formatou um PC com Pop!_OS e precisa colocar ele no laboratório, siga estes passos:

1. Instale o Pop!_OS normalmente (crie seu usuário administrador de TI, ex: `dixycat17`).
2. Copie a pasta `Nilce/` com todos os scripts para o PC novo.
3. Abra o terminal e vire **Root** (Super Administrador):
   ```bash
   sudo -i
   ```
4. Entre na pasta e instale os aplicativos pesados (se a internet estiver boa):
   ```bash
   cd /home/dixycat17/Nilce/
   bash instalar-apps.sh
   ```
5. Rode o script de deploy (ele fará o resto):
   ```bash
   bash deploy-nilce.sh
   ```
6. Pronto! O computador vai reiniciar automaticamente. Ao ligar, ele entrará direto na conta do aluno, travado, congelado e pronto para a aula.
