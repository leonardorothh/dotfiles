# Manutenção: como não quebrar o sistema

## Atualizar
- Atualize pelo menos uma vez por semana. Muito tempo sem atualizar é o que mais quebra no Arch.
- Use Configurações > Sistema > Update (ou `yay -Syu`). **Nunca** `pacman -Sy pacote`: atualização
  parcial quebra bibliotecas.
- Antes de uma atualização grande, veja as notícias em archlinux.org.
- Não desligue nem suspenda no meio. Reinicie quando o aviso de kernel aparecer.
- `.pacnew` listado depois do update: compare com `sudo pacdiff` (`pacman-contrib`).

## Depois de atualizar o Qt ou o Quickshell
O Quickshell é compilado contra uma versão do Qt. Se `qs log` disser
"built against Qt X but the system has updated to Qt Y", reinstale (`sudo pacman -S quickshell`,
ou reconstrua se for do AUR) assim que houver pacote novo. Até lá, o shell pode cair.

## Tela de login (greeter)

O greeter usa uma cópia própria do shell em `/usr/share/atol-greeter`.

- Instalar: `sudo pacman -S greetd`, depois `sudo sh tools/install-greeter.sh` e `qs ipc call greeter sync`.
- Ativar no boot: `sudo sh tools/install-greeter.sh --enable`.
- Depois de atualizar o shell, o Qt ou o Quickshell: rodar o instalador de novo.
- Para não aparecer texto nem cursor piscando entre as telas: acrescentar
  `quiet loglevel=3 vt.global_cursor_default=0` em `/etc/kernel/cmdline` e
  rodar `sudo mkinitcpio -P` (o boot é por UKI; a linha do GRUB não vale).
- Para esconder a linha do `fsck` no boot e o aviso do watchdog ao desligar:
  `sudo sh tools/quiet-boot.sh` (`--undo` desfaz). Ele guarda uma cópia da
  imagem anterior em `/boot/EFI/atol-backup/`.
- Splash de boot (Plymouth): `sudo pacman -S plymouth`, depois
  `sudo sh tools/install-plymouth.sh` (tema `atol`; outro nome como argumento).
  `--undo` desliga; rode-o antes de remover o pacote.
- O tema `atol` fica em `assets/plymouth/atol/` e as imagens saem de
  `python3 tools/gen-plymouth.py` (precisa do Pillow). Depois de mudar o tema,
  rodar o instalador de novo.
- Ver sem reiniciar: `sh tools/greeter/preview.sh` (senha falsa `atol`).
- Se falhar, aparece um login de texto. `Ctrl+Alt+F2` sempre abre um console;
  `sudo sh tools/install-greeter.sh --disable` volta ao login pelo TTY.

## Se algo quebrar

| Sintoma | Primeiro passo |
|---|---|
| Barra sumiu | `qs log` para ver o erro; depois `qs kill; qs -d` |
| Tela travada sem campo de senha | `Ctrl+Alt+F3`, login, `qs -d` (o shell retoma o lock sozinho) |
| Hyprland com erro | `hyprctl configerrors` |
| Mudança nossa quebrou algo | `git log --oneline`, depois `git revert <commit>` |
| Sistema não sobe | Kernel `linux-lts` no menu de boot; depois `pacman -U` do pacote antigo em `/var/cache/pacman/pkg` |
| Pacote novo quebrou | A lista de versões de antes está em `~/.local/state/rice/backups/` |

## Rotina

| Quando | O quê |
|---|---|
| Semanal | Update; `git push` dos dotfiles |
| Mensal | `systemctl --failed`; `journalctl -p err -b`; `coredumpctl list` |
| Mensal | `pacman -Qtdq` (órfãos); espaço com `df -h` |
| Trimestral | Restaurar um backup de teste |

## Regras que evitam dor
- Não editar arquivos em `/usr`; usar drop-ins em `/etc/...d/`.
- Poucos pacotes do AUR no caminho crítico (sessão, rede, boot), e ler o PKGBUILD.
- Mudança de sistema sempre em um arquivo próprio, com como desfazer anotado.
- Rodar `bash tests/run-all.sh` antes de commitar mudanças no shell.
