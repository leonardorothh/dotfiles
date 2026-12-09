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
