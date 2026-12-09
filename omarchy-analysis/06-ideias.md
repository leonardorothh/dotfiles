# Ideias: o que eles têm e nós não

Esforço: P (horas), M (um ou dois dias), G (mais que isso).

## Vale a pena
| Ideia | Esforço | Observação |
|---|---|---|
| Aviso de crash e de falta de memória | P | Feito nesta sessão |
| Aviso de reboot após atualizar o kernel | P | Feito nesta sessão |
| CLI `rice` para tudo, saída JSON | M | Já temos `qs ipc call`; falta um comando único com ajuda |
| `user/*.lua` e overrides fora do git | P | Verificar se já cobre todos os casos |
| OCR de uma região da tela | P | `grim` + `slurp` + `tesseract` (pacote novo) |
| Ler QR code da tela | P | `zbar` (pacote novo) |
| Menu pesquisável de ações no launcher | M | Toggles, captura, energia |
| Protetor de tela | M | Eles: `omarchy-screensaver` aos 150 s, lock aos 300 s |
| Tela de atalhos pesquisável (`SUPER+K`) | P | Já temos o editor; falta a visão rápida |
| Pop de janela (flutuante, fixa, pequena) | P | `omarchy-hyprland-window-pop` |
| Tamanho de texto único (shell, GTK, kitty) | M | |
| Teste de velocidade de disco | P | Opcional da sua lista |
| Restaurar padrão por área, com backup | M | |

## Talvez
LocalSend (porta 53317 no firewall), gravação com webcam, transcodificar mídia pelo menu,
web apps, lembretes "em X minutos", histórico de bateria de 24 h, relógio mundial, hooks do
usuário (`post-update.d`, `theme-set.d`, `battery-low.d`), Tailscale na barra, digital e FIDO2.

## Não por agora
Agentes e modelos de IA, VM Windows, ditado, jogos, plugins de shell com sandbox, fundo em vídeo
(RAM), instalador e canais próprios, Plymouth, hibernação (precisa de swap em disco).
