# Sistema e robustez

O motivo principal de o Omarchy "não quebrar" não está no shell: está em `/etc`, nos hooks do
pacman, nos serviços systemd e em `install/hardware/`.

## Ajustes em `/etc`

| Ajuste deles | Efeito | Seu PC hoje | Recomendação |
|---|---|---|---|
| `faillock.conf` `deny = 10`, 2 min | Não trancar a conta por 10 min após 3 erros | padrão (3 / 10 min) | **Sim** (você já foi bloqueado) |
| `journald` `SystemMaxUse=100M` | Limita logs | 208 MB | Sim |
| `systemd` `DefaultTimeoutStopSec=5s` | Desligamento não espera 90 s por serviço travado | padrão | Sim |
| `logind` `InhibitDelayMaxSec=15` | Dá tempo do lock confirmar antes de suspender | padrão 5 s | Sim |
| `systemd-oomd` + `ManagedOOMMemoryPressure=kill` no `app.slice` | Mata o app guloso antes de o sistema congelar | inativo | **Não ligar ainda** (ver abaixo) |
| `zram` `min(ram/2, 8192)`, prio 100 | Swap comprimido | já tem (2,8 GB zstd) | nada |
| `vm.swappiness=1` | Evita swap | 60 | **Não copiar**: com zram o Arch Wiki recomenda valor alto |
| `bbr` + `fq` | TCP melhor em Wi-Fi ruim | cubic | Opcional |
| `inotify.max_user_watches=524288` | Editores e IDEs | já 524288 | nada |
| `usbcore autosuspend=-1` | Evita periféricos USB dormindo | padrão | Só se tiver problema |
| `DefaultTimeoutStopSec` dos serviços do usuário | idem | padrão | Sim |
| `LimitNOFILE=65536` | Muitos arquivos abertos | padrão | Opcional |
| `resolved` sem LLMNR/mDNS | Menos vazamento na rede local | — | Opcional (quebra descoberta `.local`) |

Tudo marcado "Sim" está em `tools/system-tweaks.sh` (sem argumentos só mostra; `--apply` e
`--revert` com sudo). Nada disso foi aplicado: precisa do seu sudo.

### Por que não ligar o `systemd-oomd`
O Omarchy abre cada app com `uwsm-app`, num scope próprio. Aqui o Hyprland inicia os apps como
filhos dele, no mesmo cgroup da sessão: o `oomd` mata o cgroup inteiro, ou seja, poderia derrubar
a sessão toda. Antes disso é preciso lançar os apps em scopes (`uwsm`, ou
`systemd-run --user --scope` no launcher e nos atalhos). Alternativa sem essa mudança:
`earlyoom`, que mata só o maior processo. Com 5,5 GB de RAM, `earlyoom` vale a pena.

### Seu Wi-Fi (Realtek 8822CE)
No boot de hoje o kernel registrou mais de 200 linhas do `rtw88` (`failed to write TX skb`,
`failed to do dpk calibration`). A correção usual é desligar o sono profundo e o ASPM do driver:
está no `system-tweaks.sh`, aplicada só se o módulo `rtw88_8822ce` existir. Gasta um pouco mais
de bateria. Compare com `journalctl -b -k | grep -c rtw88` antes e depois.

## Proteções durante atualização
- **Guarda de reload:** hook do pacman pausa o auto-reload do Hyprland durante a transação,
  para não carregar config pela metade. Para nós só importa quando houver pacote próprio.
- **Hook que recusa `pacman -Syu` fora do `omarchy update`** (`update-pacman-guard`).
- **Verificação do boot** depois do update: só oferecem reboot se o initramfs novo existir.

## Observabilidade
- **`omarchy-crash-watch`:** lê o journal e notifica crash (coredump) e morte por falta de
  memória, com nome do app e sem repetir por 60 s. Implementado nesta sessão (versão simples).
- **Aviso de kernel atualizado:** se `/usr/lib/modules/$(uname -r)` sumiu, pedir reboot
  (USB novo e VPN param de funcionar até reiniciar). Implementado nesta sessão.

## Memória
Eles usam `MemoryLow=768M` na sessão (protege o desktop de ser empurrado para swap) e limitam
apps em máquinas grandes. Com 5,5 GB, vale revisitar junto com os scopes por app.

## Hardware
`install/hardware/` tem correções por fabricante (acer, asus, dell, lenovo, framework, nvidia,
surface, apple). Não dá para copiar em bloco. Copiar a **estrutura**: uma pasta `hardware/` com
um script por correção, cada um começando com um teste "este hardware é o meu?".

## Pacotes
A lista base deles (`install/omarchy-base.packages`) mistura sistema e apps. A nossa lista
estritamente necessária está em `packages/` (criada nesta sessão).
