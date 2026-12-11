# Atalhos do Atol

Mapa de todos os atalhos padrão (119 binds). Fonte: `hypr/.config/hypr/lua/config/binds.lua`.
`SUPER` é a tecla Windows. **SUPER+K** mostra na tela os atalhos em uso, já com as suas trocas.
Os editáveis mudam em Configurações > Atalhos; as trocas ficam em
`~/.config/atol/settings/shortcuts.json`.

## Apps

| Atalho | Ação |
|---|---|
| SUPER + T | Terminal (kitty, `apps.terminal`) |
| SUPER + E | Arquivos (nautilus, `apps.fileManager`) |
| SUPER + B | Navegador (brave, `apps.browser`) |
| SUPER + R | Launcher de apps |
| Calculadora (tecla XF86Calculator) | Calculadora do launcher |

## Shell

| Atalho | Ação |
|---|---|
| SUPER + D | Dashboard da ilha |
| SUPER + I | Configurações |
| SUPER + K | Tela com todos os atalhos |
| SUPER + CTRL + O | Menu de ações do launcher |
| SUPER + CTRL + R | Criar um lembrete (`15 o chá`) |
| SUPER + CTRL + N / B / A | Configurações de rede / Bluetooth / som |
| SUPER + CTRL + D / P | Configurações de telas / energia |
| SUPER + L | Bloquear a tela |
| SUPER + P | Modo de tela (espelhar, estender, só externa, só notebook) |
| SUPER + W | Trocar wallpaper |
| SUPER + SHIFT + W | Trocar tema |
| SUPER + SHIFT + V | Histórico da área de transferência |
| SUPER + . | Emojis |
| SUPER + N | Não perturbe |
| SUPER + SHIFT + G | Modo jogo |
| SUPER + SHIFT + C | Caffeine |
| SUPER + SHIFT + N | Luz noturna |
| SUPER + = (tecla do +) | Limpar todas as notificações |
| SUPER + Espaço | Próximo layout de teclado (a ilha mostra qual) |
| SUPER + Esc | Sair do Hyprland (aperte duas vezes para confirmar) |
| SUPER + CTRL + Z | Zoom na tela (segure para aumentar mais) |
| SUPER + CTRL + ALT + Z | Tirar o zoom |

## Print e gravação

| Atalho | Ação |
|---|---|
| Print | Abre a captura (1/2/3 = região, janela, tela; Tab = print ou gravação) |
| SUPER + SHIFT + R | Gravar a tela / parar a gravação |
| SUPER + Print | Conta-gotas de cor (copia a cor) |
| SUPER + CTRL + Print | Copiar o texto de uma área (OCR) |
| SUPER + SHIFT + Print | Ler um QR code da tela |

## Janelas

| Atalho | Ação |
|---|---|
| SUPER + Q | Fechar janela |
| SUPER + SHIFT + Delete | Fechar todas as janelas |
| SUPER + V | Alternar flutuante |
| SUPER + F | Tela cheia |
| SUPER + J | Trocar direção da divisão |
| SUPER + O | Destacar a janela (flutuante e fixa) / devolver ao mosaico |
| ALT + Tab | Próxima janela (passa por todos os workspaces) |
| ALT + SHIFT + Tab | Janela anterior |
| SUPER + setas | Mover o foco |
| SUPER + SHIFT + setas | Mover a janela |
| SUPER + CTRL + setas | Redimensionar a janela (40 px, segure para repetir) |

## Monitores

| Atalho | Ação |
|---|---|
| SUPER + SHIFT + CTRL + setas | Mandar a janela para o monitor naquela direção |
| SUPER + SHIFT + ALT + setas | Mandar o workspace para o monitor naquela direção |

## Workspaces

Cada tela tem os seus próprios workspaces de 1 a 10 (desliga em Configurações > Telas).

| Atalho | Ação |
|---|---|
| SUPER + 1 … 0 | Ir para o workspace 1 a 10 |
| SUPER + SHIFT + 1 … 0 | Mandar a janela para o workspace 1 a 10 |
| SUPER + Tab | Voltar ao workspace anterior (de novo para retornar) |
| SUPER + S | Mostrar / esconder o scratchpad |
| SUPER + SHIFT + S | Mandar a janela para o scratchpad |

## Mouse (fixos)

| Atalho | Ação |
|---|---|
| SUPER + roda para baixo | Próximo workspace |
| SUPER + roda para cima | Workspace anterior |
| SUPER + botão esquerdo | Arrastar janela |
| SUPER + botão direito | Redimensionar janela |

## Mídia (teclas do teclado, fixas)

O passo padrão de volume e brilho é 5 % (`volumeStep` e `brightnessStep` em `input.json`).

| Atalho | Ação |
|---|---|
| Volume + / − | Volume 5 % |
| ALT + Volume + / − | Volume 1 % |
| Mudo | Silenciar |
| SHIFT + Mudo | Trocar a saída de áudio |
| Mudo do microfone | Silenciar o microfone |
| Brilho + / − | Brilho 5 % |
| ALT + Brilho + / − | Brilho 1 % |
| SHIFT + Brilho + / − | Brilho máximo / mínimo |
| Luz do teclado + / − / liga-desliga | Luz do teclado |
| Touchpad (alternar / ligar / desligar) | Touchpad |
| Próxima / Play / Pause / Anterior | Controle de música |
| SUPER + ALT + → / ← / Espaço | Próxima / anterior / play-pause (sem teclas de mídia) |

## Sistema (fixos)

| Evento | Ação |
|---|---|
| Fechar a tampa | Ação escolhida em Energia e bateria (padrão: suspender) |
| Abrir a tampa | Volta da ação da tampa |
| Botão de ligar | Ação escolhida em Energia e bateria (padrão: suspender) |

## Dentro das Configurações

| Tecla | Ação |
|---|---|
| Tab / Shift+Tab | Próximo / anterior controle |
| Espaço ou Enter | Acionar o controle em foco; abrir um menu |
| ← / → | Mudar um seletor ou controle deslizante (Home e End vão às pontas) |
| ↑ / ↓ | Trocar de seção na barra lateral; andar num menu aberto |
| Esc | Fechar o menu ou sair do campo; de novo, fecha a janela |
| `/` ou Ctrl+F | Ir para a busca |
