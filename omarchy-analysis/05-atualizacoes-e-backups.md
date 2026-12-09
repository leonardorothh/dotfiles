# Atualizações e backups

## Como o Omarchy atualiza (`bin/omarchy-update`)

Ordem exata:

1. Tudo é gravado em log com `script`, e um lock impede dois updates.
2. Exige **10 GB livres** em `/`.
3. Pede a senha uma vez e mantém o sudo vivo; avisa se perder.
4. Poda o cache do pacman **antes** do snapshot (para o snapshot não segurar o lixo).
5. `omarchy-snapshot create` (snapper). Sem snapper, segue; se falhar, avisa mas não bloqueia.
6. Segura a suspensão durante o processo.
7. Pausa o `archlinux-keyring-wkd-sync` e atualiza os keyrings primeiro (com reparo do
   `pubring.kbx` órfão).
8. `pacman -Syu --noconfirm`; conflitos vão para um tratador interativo.
9. Roda as **migrações** pendentes.
10. Remove órfãos, analisa o log (initramfs falhou?), reinicia serviços marcados.
11. Ferramentas opcionais (mise, AUR) por último, sem bloquear a verificação do boot.
12. Confere os arquivos de boot e só então oferece reboot (kernel ou Hyprland atualizados).

## Como eles voltam atrás

- **btrfs + snapper**, só do subvolume raiz, `NUMBER_LIMIT=5`, sem timeline.
- Cada snapshot ganha uma **entrada no bootloader** (Limine ou systemd-boot): se o sistema não
  sobe, você escolhe o snapshot no menu e roda `omarchy-snapshot restore`.
- `/home` não entra no snapshot.
- Configs: `omarchy-refresh-config <arquivo>` salva `.bak.<data>`, copia o padrão e mostra o diff.
- Migrações numeradas com marcador; código 75 significa "adiar".

## Seu sistema hoje

- Raiz `ext4` em `/dev/nvme0n1p2`, 468 GB, 384 GB livres. **Não é btrfs.**
- Um único kernel (`linux`), sem `linux-lts` para voltar se o novo quebrar.
- Nenhuma ferramenta de snapshot instalada. `paccache.timer` desligado, cache de 3,4 GB.
- O nosso update (`scripts/system-update.sh`) já tem lock, log, notificações e migrações.

## Plano

### Fase 0, feita nesta sessão (sem root, sem pacotes novos)
- Checagem de espaço livre antes do update.
- Backup antes de cada update em `~/.local/state/rice/backups/<data>/`: lista de pacotes com
  versões, lista dos instalados por você, configurações do rice. Guarda os 5 últimos.
- Aviso de reboot quando o kernel em uso foi substituído e aviso de `.pacnew`.
- Se `timeshift` estiver instalado **e configurado**, cria um snapshot antes do update.

### Fase 1, você (10 minutos, com sudo)
```
sudo pacman -S timeshift linux-lts linux-lts-headers
sudo timeshift-gtk            # modo RSYNC, destino de preferência um disco externo
sudo systemctl enable --now paccache.timer
```
- `linux-lts` é o "plano B" mais barato que existe: aparece no menu de boot.
- No Timeshift, manter 3 snapshots, **sem** incluir `/home`.
- Para o snapshot automático do nosso update funcionar sem pedir senha duas vezes, o update já
  usa o mesmo `SUDO_ASKPASS`.

### Fase 2, backup de dados (o que snapshot não cobre)
- Dotfiles: já estão no git. Fazer `git push` com frequência é o backup deles.
- `/home` (fotos, projetos): `restic` ou `borg` para disco externo ou nuvem, com timer systemd.
  Snapshot no mesmo disco **não** é backup.

### Fase 3, só se reinstalar: btrfs
Vale se você for rodar o seu futuro script de instalação em um Arch limpo:
- subvolumes `@`, `@home`, `@var_log`, `@pkg`, `@snapshots`; `compress=zstd:1,noatime`;
- `snapper` (config `root`, `NUMBER_LIMIT=5`, sem timeline) + `snap-pac`;
- Limine com `limine-snapper-sync` (AUR), ou GRUB com `grub-btrfs`, para dar boot no snapshot;
- testar o rollback **numa VM antes** de confiar.

Converter ext4 para btrfs no lugar (`btrfs-convert`) é possível, mas arriscado e exige live USB
e backup completo. Não recomendo.

## Como testar quando voltar
1. `bash tests/system_update_test.sh` (usa comandos falsos).
2. Depois da fase 1: Configurações > Sistema > Update, e `sudo timeshift --list`.
3. Restaurar um snapshot de propósito uma vez. Backup nunca testado não é backup.
