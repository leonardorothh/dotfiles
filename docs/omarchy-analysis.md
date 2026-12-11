# Análise do Omarchy v4.6.0 comparado com o nosso atol

Data: 2026-12-05. Fonte: tag `v4.6.0` (commit `1b37ae9`) de `github.com/basecamp/omarchy`.

## Método e limites

- Só leitura de código e manual. Nada do Omarchy foi executado.
- Leitura por amostragem dirigida. `shell/` tem cerca de 200 arquivos QML/JS e `bin/` quase 700 scripts. Os painéis grandes (rede, monitor, áudio, energia) foram lidos por trechos, comentários e nomes de funções.
- Afirmações sobre o nosso atol vêm de leitura e busca no código. "Não encontrei" quer dizer exatamente isso, não prova de ausência.
- Nada sobre o nosso atol foi testado em execução nesta análise.

## Resumo

- O Omarchy é uma distro: pacotes próprios, instalador, migrações, snapshots e correções por hardware.
- No shell, estamos à frente em várias telas de configuração (aparência, janelas, entrada, VPN, proxy, IPv4 manual, regras de notificação).
- Eles estão à frente em **robustez de sistema**: atualização sem quebrar a config do usuário, recuperação de falhas, tela de bloqueio, hardware variado.
- O maior ganho para nós é copiar a **separação entre arquivos do sistema e arquivos do usuário**, antes do script de instalação.

## 1. Como o Omarchy trata a configuração

### 1.1 Camadas

| Camada | Local | Quem escreve | Sobrevive à atualização |
|---|---|---|---|
| Padrões do sistema | `/usr/share/omarchy/` (pacote pacman) | Omarchy | É substituído |
| Config do usuário | `~/.config/hypr/*.lua`, `~/.config/omarchy/` | Usuário | Sim |
| Estado gerado pela interface | `~/.local/state/omarchy/` | Painéis e scripts | Sim |
| Sistema | `/etc/...` | Scripts com sudo/polkit | Sim |

`~/.config/hypr/hyprland.lua` do usuário é pequeno e carrega nesta ordem:

1. `bootstrap.lua`: monta o `package.path` (estado, depois config, depois padrões) e limpa o cache de módulos a cada reload.
2. `default.hypr.omarchy`: todos os padrões, mais o tema atual.
3. Arquivos do usuário: `monitors`, `input`, `bindings`, `looknfeel`, `autostart`. Quase tudo vem comentado, como exemplo.
4. `default.hypr.toggles`: flags ligadas pela interface, layouts por workspace e escolhas do painel de monitor. Carregam por último, então vencem.

O usuário pode desligar blocos inteiros: `omarchy_default_bindings = false`, `omarchy_default_gestures = false`. Para trocar um atalho existe `o.rebind`.

### 1.2 Como cada tipo de escolha é persistido

| Escolha | Mecanismo |
|---|---|
| Liga/desliga visual do Hyprland (gaps, cantos, transparência, sem animação) | Copia `default/hypr/toggles/<flag>.lua` para `~/.local/state/omarchy/toggles/hypr/`. Desligar apaga o arquivo. |
| Liga/desliga de recursos (screensaver, suspend, barra) | Arquivo vazio em `~/.local/state/omarchy/toggles/<nome>` |
| Monitor (modo, posição, escala, rotação) | `~/.local/state/omarchy/monitors/settings`, uma linha por **monitor físico** (marca, modelo, serial), não por conector |
| Layout por workspace | Arquivos Lua em `~/.local/state/omarchy/workspace-layouts/` |
| Barra, dock, idle, plugins | `~/.config/omarchy/shell.json`. Substitui o padrão **inteiro**, sem merge. Se o JSON estiver quebrado, o shell usa o padrão e se recusa a sobrescrever o arquivo. |
| Tema | Gera tudo em uma pasta `next-theme` e troca de uma vez para `~/.local/state/omarchy/current/theme` |
| Templates de tema | Os do usuário em `~/.config/omarchy/themed/*.tpl` têm prioridade sobre os do sistema |
| Idioma | `~/.config/omarchy/language`, mais exports em `~/.config/uwsm/env.d/` |
| Formatos de data, número, moeda | `LC_TIME`, `LC_NUMERIC`, `LC_MONETARY`, `LC_MEASUREMENT`, `LC_PAPER` em `~/.config/uwsm/env.d/51-omarchy-region`, gerando o locale antes |
| Fuso horário | `timedatectl set-timezone` |
| DNS | Drop-in do NetworkManager, `nmcli` em cada conexão e `/etc/systemd/resolved.conf`, via sudo restrito ou pkexec |
| Bluetooth ligado/desligado | Bloqueio `rfkill`, que o `systemd-rfkill` restaura no boot |

### 1.3 Atualização e reparo

- **Migrações:** scripts numerados por timestamp em `migrations/` (centenas). Cada um roda uma vez e grava um marcador. Código de saída 75 adia sem falhar.
- **Restaurar um arquivo:** `omarchy-refresh-config hypr/input.lua` salva `.bak.<timestamp>`, copia o padrão e mostra o diff.
- **Restaurar tudo:** `omarchy reinstall configs`.
- **Guarda de reload:** pausa o auto-reload do Hyprland durante a transação do pacman, para não carregar config pela metade.
- **Snapshots:** automáticos em cada update, com rollback pelo bootloader.
- **Canais:** stable (espelho um mês atrasado), rc, edge e dev.
- **Hooks do usuário:** `~/.config/omarchy/hooks/{post-boot,post-update,theme-set,font-set,battery-low}.d/`.

### 1.4 Segurança das configs geradas

- Valores são validados com regex antes de virar Lua (nome de monitor, escala, modo).
- Temas instalados de terceiros perdem arquivos que executam código (`.lua`, configs de terminal, `vscode.json`).
- Arquivos de estado antigos que podiam injetar Lua nunca são carregados.

### 1.5 Comparação com o nosso

| Ponto | Omarchy | Nosso atol |
|---|---|---|
| Padrões e mudanças do usuário | Arquivos separados; JSON do shell sem merge | `defaults/*.json` + `settings/*.json` esparso com deep-merge. **O nosso modelo é melhor.** |
| Override livre em Lua pelo usuário | Sim | Não encontrei. Os `.lua` são os do repositório. |
| Arquivos gerados fora do git | Sim, em `~/.local/state` | Não. `gtk.css`, `colors/atol.conf`, `qt*ct.conf`, `kitty.conf`, `starship.toml` são versionados e aparecem como modificados a cada tema. |
| Migrações | Sistema completo | Um script (`scripts/migrate-settings.py`) |
| Restaurar padrão com backup | Sim | Não encontrei comando geral |
| Apps padrão | Menu: navegador, terminal, editor | Fixos em `vars.lua` (`kitty`, `nemo`, `firefox`) |
| Monitores | Por identidade física | Perfis em Configurações > Telas (conferir se a chave é a identidade ou o conector) |

### 1.6 O que adaptar (em ordem)

1. Tirar saídas geradas do git: gerar em `~/.local/state/atol/` ou `~/.cache`, e a config versionada só inclui o arquivo.
2. Um `~/.config/atol/user/*.lua` opcional, carregado depois dos padrões, fora do repositório.
3. `defaults/apps.json` (terminal, navegador, arquivos, editor) lido pelos binds, com tela "Apps padrão".
4. Pasta de migrações numeradas com marcadores, rodada pelo `system-update.sh`.
5. "Restaurar padrão" por domínio na interface (apagar a chave esparsa, com backup).
6. Arquivo de usuário quebrado nunca é sobrescrito. Conferir se `SettingsFile`/`SparseSettingsFile` já garantem isso.

## 2. Módulos importantes

### 2.1 Rede

| Recurso | Omarchy | Nós |
|---|---|---|
| Listar, conectar, esquecer, rede oculta | Sim | Sim |
| Enterprise (eduroam) | Identidade + senha | Formulário completo (EAP, fase 2, CA, domínio). Melhor. |
| IPv4 manual com reversão automática | Não vi | Sim |
| VPN (WireGuard/OpenVPN), proxy | Só Tailscale | Sim |
| Teste de velocidade | Rede e disco | Rede |
| QR code para compartilhar Wi-Fi | Sim | Não |
| Travar banda 2,4/5/6 GHz | Sim, volta atrás se falhar | Não |
| DNS global com presets e DNS over TLS | Sim | Só por conexão |
| Latência e perda (roteador e internet), taxa ao vivo | Sim | Não encontrei no painel de rede |
| Portal cativo | Janela própria, rechecagem, fecha ao conectar | Abre `neverssl.com` no navegador |
| Reiniciar Wi-Fi (`rfkill unblock` + rescan) e avisar bloqueio físico | Sim | Não encontrei |

Detalhes de estabilidade deles que valem conferir no nosso:

- Scanner só ligado com o painel aberto, com dono definido (vários monitores).
- Durante a troca de rede o painel não colapsa para "desconectado".
- Se a lista reordena, a seleção segue a mesma rede; uma linha antiga nunca desconecta a rede atual por engano.
- Toda leitura do `nmcli` com `LC_ALL=C`, porque ele traduz estados. **Conferir no nosso**, principalmente antes de adicionar português.
- Sistema: powersave do Wi-Fi e checagem de conectividade configurados; domínio regulatório definido a partir do fuso.

### 2.2 Bluetooth

Equivalentes: parear, confiar, conectar, esquecer, bateria. Nós temos a mais: renomear, bloquear, visível enquanto a página está aberta, agente próprio de pareamento.

Eles têm e nós não (ou provavelmente não):

- **Desligar persiste no boot.** Eles usam `rfkill`, porque o BlueZ não salva `Powered`. O nosso `toggle()` só escreve `adapter.enabled`, e o `AutoEnable` está no padrão. Provável bug: o Bluetooth volta ligado depois do reboot.
- Bloqueiam só os interruptores `hci*`, porque em alguns notebooks bloquear a classe toda remove o adaptador.
- **Troca a saída de áudio** automaticamente quando um fone conecta (com várias tentativas).
- Parada de scan garantida depois de fechar o painel (scan esquecido faz o áudio A2DP engasgar). Nós temos nova tentativa; testar.
- `Privacy = device` em `/etc/bluetooth/main.conf`, para controle Xbox via BLE manter o pareamento.
- Pelo CLI, comandos para tudo (`omarchy bluetooth ... --json`).

### 2.3 Tela de bloqueio e suspensão

| Ponto | Omarchy | Nós |
|---|---|---|
| Pilha PAM | Própria (`omarchy-lock-password`), 10 tentativas, bloqueio de 2 min | `login` do sistema: padrão de 3 tentativas e 10 min |
| Digital | Sim, com recuperação depois do suspend | Não |
| Shell morre com a tela travada | Detecta lock órfão e retoma | `Session.locked` só sobrevive a reload, não a reinício do processo. Há `allow_session_lock_restore`, mas ninguém retoma sozinho. |
| Tecla presa ao acordar (auto-repeat) | Ignorada no campo de senha | Não filtramos `isAutoRepeat` |
| Layout de teclado ao travar | Volta para o primeiro | Não encontrei |
| Travar antes de suspender | Inibidor próprio, confirma lock seguro, notificação crítica se falhar | `hypridle` com `inhibit_sleep = 3`. Cobre o principal; sem aviso de falha. |
| Pontos de senha longa | Encolhem para caber | Testar |
| Foco depois de troca de VT / suspend | Tratado | Temos refoco em `onActiveFocusChanged` |
| Blanking depois de travar | Timer próprio, ciente de suspend e teclas de volume | Timer global de idle |
| Wallpaper em vídeo | Quadro parado | Não se aplica |

### 2.4 Telas

- Igual: arrastar arranjo, escala, resolução, rotação, espelhar.
- Deles: presets de escala que sempre resultam em pixels inteiros, **tamanho de texto único** (shell, GTK e terminal juntos), `GDK_SCALE` automático, tratamento de tampa (com monitor externo desliga a tela interna; na tomada nunca suspende por queda momentânea), workspaces 1 a 10 por monitor.
- Nosso: identificar telas, perfis, perguntar ao conectar, DDC.
- Atenção para o seu item "não deixar config específica de hardware": eles assumem tela 2x (`GDK_SCALE=2`) e depois corrigem. Não copiar essa suposição.

### 2.5 Áudio, energia, idle, notificações

- **Áudio:** equivalente (saída, entrada, por app). Deles: ajuste de equalização por modelo de notebook, reiniciar subsistema, mic mute geral.
- **Energia:** deles têm histórico de 24 h de bateria e tempo de tela, perfil separado para tomada e bateria, limite de carga e "carregar até o fim só desta vez". Seu notebook não expõe `charge_control_end_threshold`, então o limite de carga não vale aqui. Nós temos saúde e ciclos, ações de tampa e botão, brilho automático.
- **Idle:** deles têm screensaver (texto/ASCII animado, antes do lock), "Stay Awake" persistido e inibidores por app. Nós temos dim, tela, suspend e Caffeine.
- **Notificações:** deles empilham por app em leque, botão "copiar código" (fora do histórico, apagado em 1 min), links clicáveis, controle total por teclado, sanitização de markup. Nós temos agenda de DND, regras por app e comportamento em jogos e fullscreen.

### 2.6 Protetor de tela

`services/idle`: aos 150 s roda o screensaver (arte ASCII da marca com efeitos, no terminal, `screensaver.py`), aos 300 s trava. O usuário troca o texto ou converte uma imagem em ASCII.

## 3. App de configurações

O Omarchy **não tem uma janela única de configurações**. Tem um menu em árvore (`Super + Space`, definido em `default/omarchy/omarchy-menu.jsonc`) mais painéis na barra. Muitas opções avançadas abrem o arquivo no editor e reiniciam o processo ao fechar.

### O que o menu deles tem e o nosso app não tem

| Área | Itens |
|---|---|
| Apps padrão | Navegador, terminal, editor, ditado |
| Região | Idioma, formatos, fuso horário, "atualizar hora" |
| Rede | DNS global, hostname (temos em Usuário/Bluetooth), QR |
| Segurança | Digital, FIDO2, SSH (servidor e agente), sudo sem senha temporizado, login automático, Secure Boot |
| Conta | Trocar senha (disco e login juntos) |
| Instalar/Remover | Pacotes, AUR, web apps, TUIs, navegadores, editores, jogos, serviços, temas, fontes |
| Atualizar | Canal, kernel, firmware, restaurar configs, reiniciar Wi-Fi/Bluetooth/áudio/trackpad |
| Sistema | Snapshots, hibernar, reboot para BIOS, reset de fábrica |
| Hardware | Tela do notebook, touchpad, touchscreen, GPU híbrida, haptics |
| Aparência | Posição da barra (4 lados), formatos de relógio, marca (screensaver/sobre), proporção de janela única, fonte do sistema |
| Extensão | Plugins (ativar, instalar de git), entradas próprias no menu |

### O que o nosso tem e o deles não (ou é mais fraco)

Editor visual de janelas (layouts, gaps, blur, sombras, foco), entrada completa com editor de atalhos, cursores e ícones, wallpaper por monitor com opções de encaixe e transição, VPN, proxy, IPv4 manual, regras de notificação, dock configurável, modo notch.

## 4. Funcionalidades que eles têm e nós não

Esforço estimado: P (pequeno), M (médio), G (grande).

| Funcionalidade | O que é | Esforço | Vale? |
|---|---|---|---|
| Seletor de tema/wallpaper por atalho | Grade com preview, `Super+Ctrl+T` / `+W` | M | Sim, já está na sua lista |
| Menu de ações no launcher | Tudo pesquisável: toggles, captura, sistema | M | Sim |
| Tela de atalhos (`Super+K`) | Lista pesquisável e executável | P | Sim |
| Seletor de cor na tela | `hyprpicker` | P | Sim |
| OCR de região | `tesseract` | P | Sim |
| Ler QR de região | `zbar` | P | Talvez |
| Gravação com mic e webcam, normalização de áudio | `gpu-screen-recorder` | M | Talvez |
| Lembretes | "me avise em X min" com mensagem | P | Pouco: Focus já cobre parte |
| Compartilhar arquivos | LocalSend | P | Talvez (precisa porta no firewall) |
| Transcodificar mídia | Menu com tamanho e formato | P | Talvez |
| Relógio mundial | Cidades, clima, globo | M | Não é prioridade |
| Web apps | Site vira app | P | Talvez |
| Layout por workspace persistente | dwindle/floating/scrolling | M | Sim |
| Pop de janela, transparência por janela, zoom | Atalhos de janela | P | Sim |
| Backgrounds em vídeo e intros | Motor próprio | G | Não: seu PC tem 5,5 GB |
| Plugins de shell | Manifesto e sandbox parcial | G | Só se o projeto crescer |
| CLI `atol` | Um comando para tudo, saída JSON | M | Sim, facilita manutenção e IA |
| Idiomas | 40+ catálogos JSON | M | Sim, ver abaixo |
| Fallback sem GPU | Detecta llvmpipe e desliga blur/animação | P | Sim, para outros PCs e VMs |
| Ditado, agentes de IA, modelos locais, Windows VM, jogos | Específicos | G | Não por agora |

### Idiomas: a forma mais simples (seu item "en, pt, es")

O `I18n.qml` deles é pequeno: lê o código do idioma de um arquivo observado, carrega `en/shell.json` e sobrepõe o catálogo do idioma, então tradução faltando cai no inglês. Uso: `I18n.t("network.turnWifiOn")`, com `tn()` para plural. Troca sem reiniciar. Para nós: um singleton equivalente e três JSONs. O custo real é extrair os textos fixos das páginas.

### Data, hora e formatos (seu item)

- Fuso: `timedatectl set-timezone` via polkit.
- Formatos: gerar o locale e exportar as variáveis `LC_*` separadas de `LANG`, para a interface manter o idioma.
- Aplicar na sessão viva com `hl.env` e reiniciar o shell. Apps abertos mantêm o antigo.

## 5. Sistema, pacotes e instalação

- Firewall: `ufw` com entrada negada, saída liberada, porta 53317 para LocalSend, `ufw-docker`. **No nosso PC o `ufw` não está instalado** (não verifiquei outra solução de firewall). Seu item da tela de firewall pode usar essa mesma base.
- Lockout: sobem `faillock` para 10 tentativas e 2 min. Já passamos por bloqueio de 10 min aqui.
- Energia: drop-ins de `logind` (botão de energia, atraso do inibidor, tampa na tomada).
- Hardware: dezenas de correções em `install/hardware/` por fabricante. É o motivo principal da estabilidade em vários PCs. Não dá para copiar em bloco; criar uma pasta igual e adicionar caso a caso.
- Pacotes: separados em `omarchy-base`, `other` e por arquitetura. Copiar a ideia: `packages/core`, `packages/optional`, `packages/hardware`.
- Rede no instalador: desativa `iwd` e `systemd-networkd` que competem com o NetworkManager.
- Rollback: eles dependem de btrfs. **Nossa raiz é ext4**, então snapshot nativo não se aplica; alternativa é `timeshift` em modo rsync.
- Testes: há uma pasta de testes grande para scripts e modelos JS (`*Model.js` separado do QML e testável com Node). Nós já fazemos isso em parte (`*Logic.js`).

## 6. Pontos para testar no nosso atol

Ordem sugerida. "Código" quer dizer confirmado por leitura; o comportamento ainda precisa de teste.

| # | Ponto | Confiança | Teste |
|---|---|---|---|
| 1 | Bluetooth volta ligado depois do reboot | Provável | Desligar, reiniciar |
| 2 | Shell morto com tela travada não retoma o lock | Código | Testar só com TTY pronto (`Ctrl+Alt+F3`) |
| 3 | Lock usa `login`: 3 erros bloqueiam por 10 min | Código | Decidir limite próprio |
| 4 | Tecla que acorda a tela pode repetir no campo de senha | Hipótese | Tela apagada, segurar uma tecla |
| 5 | Layout de teclado não volta ao principal no lock | Provável | Trocar layout e travar |
| 6 | `Network.qml` não define `LC_ALL=C` ao chamar `nmcli`; mensagens e estados traduzidos podem quebrar a interpretação | Código (ausência); efeito a testar | Rodar o shell com `LANG=pt_BR.UTF-8` |
| 7 | Fone Bluetooth conecta mas o áudio não muda | A verificar (o WirePlumber pode já trocar) | Conectar fone |
| 8 | Domínio regulatório Wi-Fi não definido (`/etc/conf.d/wireless-regdom` não existe) | A verificar | Instalar `iw` e rodar `iw reg get` |
| 9 | `nm-applet` ainda no autostart junto com o nosso shell | Código | Ver se ainda é necessário como agente de senhas |

## 7. Plano sugerido, ligado ao `pendentes.md`

1. **Correções de robustez** (itens 1 a 6 acima). Pequenas e de alto valor.
2. **Separar sistema, usuário e gerado** (seção 1.6). Pré-requisito para "configs default no GitHub" e para o script de instalação.
3. **Apps padrão + região (data, hora, formatos)**.
4. **Idiomas** (antes de criar muitas telas novas).
5. **Seletor de tema e wallpaper**, tela de atalhos, seletor de cor, OCR.
6. **Firewall**, QR do Wi-Fi, DNS global, banda.
7. **Listas de pacotes, instalador, migrações**.
8. **Screensaver e greeter**. Para o greeter, eles usam `greetd` com tela própria (`etc/pam.d/greetd-greeter`); esta parte não foi estudada a fundo.

## 8. A VM ainda vale?

Para decidir funcionalidades e arquitetura, não. Para sentir o menu, as transições de tema, o lock e o screensaver, sim. Com 5,5 GB de RAM ela ficará lenta, e o Omarchy desliga animações quando não há GPU, o que esconde justamente o que se quer ver. Os vídeos oficiais e o manual (com imagens) são uma alternativa mais barata.
