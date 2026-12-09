# Rede

Arquivos deles: `shell/plugins/panels/network/` (Panel.qml 2375 linhas, Model.js),
`bin/omarchy-network-*`, `etc/NetworkManager/`, `etc/udev/rules.d/99-omarchy-wifi-powersave.rules`,
`install/hardware/{network,set-wireless-regdom}.sh`.
Nossos: `services/Network.qml`, `modules/settings/NetworkPage.qml`, `scripts/wifi-*.sh`,
`scripts/captive-portal.sh`, `scripts/portal-dns.sh`.

## O que já temos igual ou melhor

Listar, conectar, esquecer, rede oculta, Enterprise com formulário completo (EAP, fase 2, CA,
domínio), IPv4 manual com reversão por timer do systemd, VPN WireGuard/OpenVPN, proxy, firewall,
SSH, QR code, banda travada, DNS global, teste de velocidade, latência, portal cativo com DNS
da própria rede, reiniciar Wi-Fi, `nmcli` sempre com locale C.

## Coisas deles que valem a pena

### Segredo fora da linha de comando
`omarchy-network-wifi` grava a senha com `nmcli connection edit` lendo do **stdin**
(`set wifi-sec.psk ...`, `save`, `quit`). Assim a senha não aparece em `/proc/<pid>/cmdline`,
que qualquer processo local lê. O nosso passava `password <senha>` como argumento.

### Perfil quebrado é apagado
Conexão nova é criada com `connection.autoconnect no`; só vira `yes` depois que sobe. Se falhar
ou for cancelada, o perfil é removido (se era novo) ou o `key-mgmt` volta ao anterior (se já
existia). O nosso `device wifi connect` deixava um perfil "conhecido" com senha errada.

### WPA3 puro
Eles olham o scan: se a rede anuncia só SAE/WPA3, usam `key-mgmt sae`; senão `wpa-psk`.
Rede **oculta** WPA3 no nosso sempre usava `wpa-psk`.

### Validação da senha
8 a 63 caracteres, ou 64 hexadecimais; sem espaço no início/fim e sem quebra de linha.

### Ajustes de sistema (precisam de root)

| Arquivo deles | O que faz | Para nós |
|---|---|---|
| `conf.d/omarchy-wifi-powersave.conf` | `wifi.powersave = 2` (desligado) como padrão | Evita picos de latência e quedas. Recomendado. |
| `dispatcher.d/90-omarchy-wifi-powersave` + udev | Liga powersave só na bateria e só em placas testadas (Intel AX, QCA) | Opcional; a lista deles é de IDs PCI específicos |
| `conf.d/omarchy-connectivity.conf` | URL própria de checagem de conectividade | Não copiar: o endpoint é deles. O do Arch já funciona |
| `dispatcher.d/90-omarchy-resync-time` | Reinicia o `timesyncd` quando a rede sobe | Barato e útil (relógio errado depois de suspender) |
| `set-wireless-regdom.sh` | `WIRELESS_REGDOM` a partir do fuso (BR) | Precisa do pacote `wireless-regdb` (não instalado) |
| `sysctl.d/90-omarchy-arp.conf` | `arp_ignore=1`, `arp_announce=2` | Só importa com cabo e Wi-Fi na mesma rede |
| `network.sh` | Desativa `iwd`/`systemd-networkd` e mascara `*-wait-online` | Para o script de instalação |

`tools/system-tweaks.sh` (criado nesta sessão) aplica os itens seguros; veja o REPORT.

### Menores
- Portal cativo: janela própria que fecha sozinha quando a internet volta, e pausa o exit node
  do Tailscale durante o login.
- Seleção da lista segue a rede, não o índice, quando o scan reordena; e a lista não muda de
  ordem enquanto a senha está sendo digitada (`sortWifiRows(rows, held)`).
- Dados de linha são só primitivos (não guardam o objeto `WifiNetwork`): evita segfault do
  Quickshell quando o NetworkManager destrói o objeto no meio.
- Ícone de sinal com cortes calibrados para as duas fórmulas de força do NetworkManager.
- CLI `omarchy network wifi status|connect|forget|band --json`.
