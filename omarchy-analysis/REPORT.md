# Relatório da sessão de 2026-12-09

Branch `feat/omarchy-parity`, criada a partir de `feat/campus-wifi`. Nada foi enviado (`push`)
nem mesclado. Testes: **71 de 71 passando** (`bash tests/run-all.sh`). O shell está rodando e
`hyprctl configerrors` está vazio.

O primeiro commit guarda as suas mudanças que estavam soltas (tema claro no GTK/Qt e a regra
da calculadora). `pendentes.md` e `binds.md` não foram tocados nem commitados.

## Feito

### Análise do Omarchy
Pasta `omarchy-analysis/`: rede, Bluetooth, monitores, sistema, atualizações e backups
(com plano) e lista de ideias.

### Correções nos módulos core
| Módulo | O que mudou |
|---|---|
| Rede | Senha de Wi-Fi vai por stdin, não pela linha de comando |
| Rede | Rede nova que falha não deixa perfil "salvo" quebrado |
| Rede | WPA3 puro usa `sae`; senha validada (8 a 63) antes de conectar |
| Bluetooth | Fone ou caixa que conecta vira a saída de áudio |
| Bluetooth | Busca confirmada depois de fechar a página é parada; busca que morre é religada |
| Bluetooth | Dispositivos sem nome saem da lista |
| Telas | Monitor que sobe sem modo (0x0) provoca reload, até 5 vezes, com intervalo crescente |
| Atualização | Checa espaço, salva lista de pacotes e suas configs, snapshot se houver Timeshift, avisa reboot e `.pacnew` |

### Novidades
- Aviso quando um programa trava ou é morto por falta de memória (Configurações > Notificações).
- Destaque de sintaxe no comando do prompt de `sudo`.
- Protetor de tela próprio em ASCII, ligado por padrão aos 2,5 minutos (Configurações > Energia).
  Para ver agora: `qs ipc call screensaver start`.
- `tools/system-tweaks.sh`: ajustes de `/etc`, só mostra se rodado sem argumentos.
- `packages/core.txt` e `optional.txt`.
- `docs/manutencao.md` (dicas para não quebrar), `README.md`, `tests/run-all.sh`.
- `qt5ct`/`qt6ct` não têm mais o seu caminho de home fixo.

## O que foi testado ao vivo e o que não foi

Testado: carregamento a frio do shell; gravação de senha pelo `nmcli` com perfis descartáveis
(já apagados); aviso de crash (derrubei um processo de teste de propósito); prompt de `sudo` e
protetor de tela por captura de tela; ligar e desligar a busca Bluetooth.

**Não testado com hardware real. Teste quando puder:**
1. Entrar numa rede Wi-Fi nova, e outra vez com a senha errada.
2. Reconectar na rede da faculdade (Enterprise).
3. Conectar o fone Bluetooth tocando música.
4. Um update de verdade pelo botão.
5. Ligar o protetor de tela em 1 minuto e esperar.

## Precisa de você (sudo ou pacotes)

1. **Quickshell x Qt:** o log avisa que o Quickshell foi compilado com Qt 6.12.0 e o sistema tem
   6.12.1, com risco de crash. Reinstale quando houver pacote novo (`sudo pacman -S quickshell`).
2. **Ajustes de sistema:** veja `sh tools/system-tweaks.sh`, depois `sudo ... --apply`.
   Inclui a correção do seu Wi-Fi Realtek (centenas de erros `rtw88` neste boot) e o limite de
   senhas erradas.
3. **Rollback:** `sudo pacman -S timeshift linux-lts linux-lts-headers` (plano em
   `05-atualizacoes-e-backups.md`).
4. **Domínio regulatório:** `sudo pacman -S wireless-regdb` antes do item 2.
5. **Memória:** considere `earlyoom`. Não ligue o `systemd-oomd` (motivo no documento 04).
6. Há uma atualização do `hyprland` pendente (`-3` para `-4`).

## Incidentes da sessão (corrigidos)

- O meu primeiro runner de testes incluiu `no_orphans_test.sh`, que reinicia o shell de
  verdade. O shell ficou com o ambiente do meu terminal por alguns minutos; reiniciei pelo
  Hyprland e o teste agora só roda com `LIVE=1`.
- Coloquei por engano `qs ipc call session exit` (arma a saída do Hyprland) no meio de um comando
  de verificação. A permissão bloqueou; nada foi executado.
- Reiniciei o shell algumas vezes (inclusive um minuto na versão antiga, para comparar memória).

## Não fiz, de propósito

| Item | Motivo |
|---|---|
| Atalhos novos do Omarchy | A coluna "Decisão" de `binds-vs-omarchy.md` está vazia; é escolha sua |
| Greeter | Precisa instalar `greetd` e mexer no login; arriscado sem você |
| Ligar `systemd-oomd` | Poderia derrubar a sessão inteira |
| Cursores, ícones, fastfetch, neovim | Você marcou como adiado |
| Instalador, refatoração geral, skill do projeto | Você marcou "não fazer agora" |

## Observações

- `binds.md` ainda diz `SUPER+F` para flutuar e tela cheia e `SUPER+S` para configurações e
  scratchpad. O código usa `V`/`F` e `I`/`S`. Se o arquivo valer, me diga.
- O shell usa cerca de 315 MB (PSS) logo após iniciar, igual a antes desta sessão. Fica como
  próximo alvo do seu item "ocupar menos RAM".
- Se algo não agradar, cada mudança é um commit separado: `git log` e `git revert`.
