# Análise do Omarchy (branch `quattro`)

Data: 2026-12-09. Fonte: `github.com/basecamp/omarchy`, branch `quattro`, commit `e828d50c0`.
A análise anterior (`docs/omarchy-analysis.md`, tag `v4.6.0`) continua válida como histórico;
esta pasta é a versão nova e mais detalhada, comparada com o nosso rice como ele está hoje.

## Método e limites

- Só leitura de código. Nada do Omarchy foi executado.
- Leitura dirigida: rede, Bluetooth, monitores, atualização, snapshots, migrações, `/etc`,
  serviços systemd e lista de pacotes. O repositório tem mais de 700 scripts em `bin/`;
  agentes de IA, jogos, VM Windows e hardware de outros fabricantes foram ignorados de propósito.
- "Não temos" quer dizer "não encontrei no nosso código".

## Documentos

| Arquivo | Assunto |
|---|---|
| [01-rede.md](01-rede.md) | Wi-Fi, Ethernet, portal cativo, ajustes de sistema |
| [02-bluetooth.md](02-bluetooth.md) | Energia, descoberta, áudio, privacidade LE |
| [03-monitores.md](03-monitores.md) | Hotplug, tampa, escala, recuperação |
| [04-sistema-e-robustez.md](04-sistema-e-robustez.md) | systemd, kernel, memória, crashes, pacotes |
| [05-atualizacoes-e-backups.md](05-atualizacoes-e-backups.md) | Como eles atualizam e voltam atrás, e o nosso plano |
| [06-ideias.md](06-ideias.md) | Tudo o que eles têm e nós não, com valor e esforço |
| [REPORT.md](REPORT.md) | O que foi feito nesta sessão e o que falta você testar |

## Conclusão em cinco linhas

1. Nos três módulos que você citou o nosso rice já está no nível deles ou acima na interface.
2. As lacunas reais são pontuais: segredo do Wi-Fi na linha de comando, perfil quebrado deixado
   para trás, áudio Bluetooth que não troca sozinho, scan que pode vazar, tela sem modo (0x0).
3. A grande diferença deles é de **sistema**: snapshot antes de atualizar, ajustes em `/etc`,
   correções por hardware e avisos de crash/falta de memória.
4. A sua raiz é **ext4**, não btrfs: o rollback deles não se aplica sem reinstalar ou usar
   `timeshift` em modo rsync (ver 05).
5. Muita coisa deles só faz sentido para uma distro (instalador, canais, pacotes próprios).
