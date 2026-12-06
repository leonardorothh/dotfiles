# Binds do Atol comparados com os do Omarchy

Data: 2026-12-05. Fonte do Omarchy: tag `v4.6.0` (commit `1b37ae9`), `default/hypr/bindings/*.lua`.
Fonte do Atol: `hypr/.config/hypr/lua/config/binds.lua` (79 binds, tarefa 3.4).

Como ler:

- **Atol** e **Omarchy**: a tecla de cada um para a mesma ação. `—` quer dizer que não existe.
- **Nota**: conflito de tecla ou diferença de comportamento.
- **Decisão**: em branco, para você marcar (manter, trocar para a do Omarchy, adicionar, remover).
- No Omarchy, `code:20` é a tecla `-`, `code:21` é `=`, `code:49` é a crase e `code:34`/`code:35` são `[`/`]` (layout US).

## 1. Ações que os dois têm

### Apps e shell

| Ação | Atol | Omarchy | Nota | Decisão |
|---|---|---|---|---|
| Terminal | SUPER+T | SUPER+Return | No Omarchy, SUPER+T alterna flutuante | |
| Gerenciador de arquivos | SUPER+E | SUPER+SHIFT+F | Omarchy: SUPER+ALT+SHIFT+F abre na pasta atual | |
| Navegador | SUPER+B | SUPER+SHIFT+B e SUPER+SHIFT+Return | Omarchy: SUPER+SHIFT+ALT+B abre janela privada | |
| Launcher de apps | SUPER+R | SUPER+ALT+Space | Omarchy: SUPER+Space abre o menu principal | |
| Configurações / menu principal | SUPER+I | SUPER+Space (menu Omarchy) | No Omarchy, SUPER+I troca o idioma de entrada | |
| Bloquear tela | SUPER+L | SUPER+CTRL+L | No Omarchy, SUPER+L alterna o layout do workspace | |
| Sair do Hyprland / menu do sistema | SUPER+SHIFT+M | SUPER+Escape (menu do sistema) | No Atol, SUPER+Escape desfaz uma mudança de tela | |
| Seletor de wallpaper | SUPER+W | SUPER+CTRL+W e SUPER+CTRL+Space | No Omarchy, SUPER+W fecha a janela | |
| Seletor de tema | SUPER+SHIFT+W | SUPER+CTRL+T e SUPER+SHIFT+CTRL+Space | No Omarchy, SUPER+SHIFT+W abre o Omawrite | |
| Histórico da área de transferência | SUPER+SHIFT+V | SUPER+CTRL+V | | |
| Emojis | SUPER+. | SUPER+CTRL+E | No Omarchy, SUPER+CTRL+. converte mídia | |
| Telas / modo de projeção | SUPER+P (popup) | SUPER+CTRL+D (painel) | No Omarchy, XF86Display alterna o layout do workspace | |
| Não perturbe | SUPER+N | SUPER+CTRL+ALT+, | | |
| Caffeine / não bloquear por inatividade | SUPER+SHIFT+C | SUPER+CTRL+I | No Omarchy, SUPER+SHIFT+C abre o Calendar (web app) | |
| Modo jogo | SUPER+SHIFT+G | — (só pelo menu Toggle, SUPER+CTRL+O) | No Omarchy, SUPER+SHIFT+G abre o Signal | |
| Seletor de cor | SUPER+SHIFT+X | SUPER+Print | No Omarchy, SUPER+SHIFT+X abre o X (web app) | |
| Trocar layout do teclado | SUPER+M | SUPER+I / SUPER+SHIFT+I (fcitx) | No Omarchy, SUPER+M minimiza a janela para o dock | |

### Captura

| Ação | Atol | Omarchy | Nota | Decisão |
|---|---|---|---|---|
| Print de região | Print | Print (seletor de região com teclado) | Omarchy: Enter pega a janela, Tab troca de janela, setas escolhem | |
| Print de região e editar | SHIFT+Print | — | | |
| Print da janela | SUPER+Print | — (Enter dentro do seletor) | No Omarchy, SUPER+Print é o seletor de cor | |
| Print da tela inteira | CTRL+Print | — (CTRL+Enter dentro do seletor) | | |
| Gravar tela | SUPER+SHIFT+R | ALT+Print | Omarchy: SUPER+SHIFT+CTRL+ALT+C grava sem áudio | |
| Menu de captura | — | SUPER+CTRL+C | | |

### Janelas

| Ação | Atol | Omarchy | Nota | Decisão |
|---|---|---|---|---|
| Fechar janela | SUPER+C | SUPER+W e SUPER+Q | No Omarchy, SUPER+C é copiar universal | |
| Alternar flutuante | SUPER+V | SUPER+T | No Omarchy, SUPER+V é colar universal | |
| Alternar divisão | SUPER+J | SUPER+J | igual | |
| Tela cheia | SUPER+F | SUPER+F | igual | |
| Mover janela (setas) | SUPER+SHIFT+setas | SUPER+SHIFT+setas (troca de lugar) | mesma tecla; no dwindle o efeito é parecido | |
| Redimensionar janela | SUPER+CTRL+setas (40 px) | SUPER+- / SUPER+= (com SHIFT na vertical; ALT pouco, CTRL muito) | No Omarchy, SUPER+CTRL+setas move o foco no grupo | |
| Foco (setas) | SUPER+setas | SUPER+setas | igual | |
| Arrastar / redimensionar com mouse | SUPER+botão esq. / dir. | SUPER+botão esq. / dir. | igual | |

### Workspaces

| Ação | Atol | Omarchy | Nota | Decisão |
|---|---|---|---|---|
| Ir para workspace 1–10 | SUPER+1…0 | SUPER+1…0 | igual (no Omarchy, cada monitor tem os seus 1–10) | |
| Mover janela para workspace | SUPER+SHIFT+1…0 | SUPER+SHIFT+1…0 | igual | |
| Scratchpad | SUPER+S | SUPER+S | igual | |
| Mover janela para o scratchpad | SUPER+SHIFT+S | SUPER+ALT+S | No Omarchy, SUPER+SHIFT+S abre o Google Maps | |
| Workspace seguinte / anterior (roda) | SUPER+roda | SUPER+roda | igual | |

### Mídia e sistema

| Ação | Atol | Omarchy | Nota | Decisão |
|---|---|---|---|---|
| Volume, mudo, microfone | teclas XF86 | teclas XF86 | igual; o passo do Atol vem de `input.json` | |
| Brilho | teclas XF86 | teclas XF86 | igual | |
| Faixa anterior / seguinte, play / pause | teclas XF86 | teclas XF86 | igual | |
| Tampa do notebook | ação das configurações | script do Omarchy | mesma ideia | |
| Botão de energia | ação das configurações | menu de energia | | |

## 2. Só o Atol tem

| Ação | Atol | Nota | Decisão |
|---|---|---|---|
| Dashboard da ilha | SUPER+D | Omarchy abre painéis da barra com SUPER+CTRL+1…9 | |
| Desfazer mudança de tela | SUPER+Escape | funciona com a tela bloqueada | |
| Print de região e editar | SHIFT+Print | | |

## 3. Só o Omarchy tem

### Janelas e layout

| Ação | Omarchy | Tecla livre no Atol? | Decisão |
|---|---|---|---|
| Fechar todas as janelas | CTRL+ALT+Delete | sim | |
| Tela cheia "em mosaico" (tiled) | SUPER+CTRL+F | sim | |
| Largura total (maximizar) | SUPER+ALT+F | sim | |
| Soltar janela (flutuante e fixa em todos os workspaces) | SUPER+O | sim | |
| Salvar / restaurar largura da janela | SUPER+ALT+Home / SUPER+Home | sim | |
| Alternar layout do workspace | SUPER+L / SUPER+ALT+L | não: SUPER+L é bloquear | |
| Alternar transparência da janela | SUPER+Backspace | sim | |
| Alternar gaps | SUPER+SHIFT+Backspace | sim | |
| Janela única em formato quadrado | SUPER+CTRL+Backspace | sim | |
| Minimizar para o dock | SUPER+M | não: SUPER+M é layout do teclado | |
| Alt+Tab entre janelas | ALT+Tab / ALT+SHIFT+Tab | sim | |
| Grupos (abas de janelas) | SUPER+G, SUPER+ALT+G, SUPER+ALT+setas, SUPER+ALT+Tab, SUPER+CTRL+←/→, SUPER+ALT+1…5 | SUPER+ALT+* livre; SUPER+CTRL+setas é redimensionar | |

### Workspaces e monitores

| Ação | Omarchy | Tecla livre no Atol? | Decisão |
|---|---|---|---|
| Mover janela sem seguir | SUPER+SHIFT+ALT+1…0 | sim | |
| Workspace seguinte / anterior / último | SUPER+Tab / SUPER+SHIFT+Tab / SUPER+CTRL+Tab | sim | |
| Mover workspace para outro monitor | SUPER+SHIFT+ALT+setas | sim | |
| Mover janela para outro monitor | SUPER+SHIFT+CTRL+setas | sim | |
| Foco no monitor seguinte / anterior | CTRL+ALT+Tab / CTRL+ALT+SHIFT+Tab | sim | |
| Escala do monitor +/− | SUPER+/ e SUPER+ALT+/ | sim | |
| Desligar tela do notebook / espelhar | SUPER+CTRL+Delete / SUPER+CTRL+ALT+Delete | sim | |
| Console estilo Quake (terminal suspenso) | SUPER+crase, SUPER+SHIFT+crase | sim | |

### Shell, notificações e utilidades

| Ação | Omarchy | Tecla livre no Atol? | Decisão |
|---|---|---|---|
| Lista de atalhos (ajuda) | SUPER+K | sim | |
| Mostrar / esconder a barra | SUPER+SHIFT+Space | sim | |
| Abrir / dispensar última notificação | SUPER+, | sim | |
| Dispensar todas as notificações | SUPER+SHIFT+, | sim | |
| Histórico de notificações | SUPER+SHIFT+ALT+, | sim | |
| Painéis rápidos: áudio, Bluetooth, rede, energia | SUPER+CTRL+A / B / N / P | sim | |
| Calendário, relógio mundial | SUPER+CTRL+ALT+D / E | sim | |
| Mostrar hora, bateria, clima | SUPER+CTRL+ALT+T / B / W | sim | |
| Monitor de atividade | SUPER+SHIFT+T | sim | |
| Zoom na tela / resetar | SUPER+CTRL+Z / SUPER+CTRL+ALT+Z | sim | |
| Texto de print (OCR) | SUPER+CTRL+Print | sim | |
| Compartilhar arquivo | SUPER+CTRL+S | sim | |
| Lembretes | SUPER+CTRL+R e variações | sim | |
| Menu de hardware | SUPER+CTRL+H | sim | |
| Copiar / colar / recortar / selecionar tudo universal | SUPER+C / V / X / A | não: SUPER+C fecha, SUPER+V flutua | |
| Ditado por voz | ALT+Space | sim | |

### Mídia extra

| Ação | Omarchy | Tecla livre no Atol? | Decisão |
|---|---|---|---|
| Brilho máximo / mínimo | SHIFT+XF86MonBrightnessUp/Down | sim | |
| Volume e brilho de passo fino | ALT+teclas de volume / brilho | sim | |
| Luz do teclado | XF86KbdBrightnessUp/Down, XF86KbdLightOnOff, CTRL+brilho | sim | |
| Ligar / desligar touchpad | XF86TouchpadToggle/On/Off | sim | |
| Trocar saída de áudio | SHIFT+XF86AudioMute | sim | |
| Trocar fonte de mídia | SHIFT+XF86AudioPlay/Pause | sim | |
| Ejetar mídia | XF86Eject | sim | |
| Calculadora | XF86Calculator, SUPER+SHIFT+Q | sim | |

### Apps e web apps do Omarchy

Atalhos para apps que o Omarchy instala: Tmux, Herdr, Obsidian, Omawrite, Docker, música, senhas,
editor (SUPER+SHIFT+N), e web apps em SUPER+SHIFT+letra (ChatGPT, Signal, WhatsApp, YouTube, Email,
Calendar, Maps, Photos, X). O Atol não instala esses apps; isso fica para `apps.json` (lote 5) ou
para os binds personalizados do usuário.
