# Bluetooth

Arquivos deles: `shell/plugins/panels/bluetooth/`, `bin/omarchy-bluetooth*`,
`bin/omarchy-audio-output-set-default`, `bin/omarchy-apply-bluetooth-privacy`.
Nossos: `services/BluetoothStatus.qml`, `services/BluetoothAgent.qml`,
`modules/settings/BluetoothPage.qml`, `scripts/bt-power.sh`, `scripts/bt-agent.py`.

## Onde estamos à frente
O agente deles (`bt-agent -c NoInputNoOutput`) **aceita qualquer pareamento sozinho**. O nosso
mostra o código, pede confirmação, recusa com a tela travada ou fora do modo pareável e some o
adaptador da vizinhança quando a página fecha. Também temos renomear, bloquear e confiar.

## O que já foi adotado antes desta sessão
Desligar via `rfkill` (persiste no boot), bloqueando só os `hci*`.

## Coisas deles que valem a pena

| Item | Como eles fazem | Nosso antes |
|---|---|---|
| Áudio troca sozinho ao conectar fone | Procura o sink pelo endereço MAC, até 8 vezes a cada 500 ms, define como padrão e move os streams | Só se o WirePlumber trocasse; depois que você escolhe uma saída, ele não troca |
| Scan não vaza | "Dívida" de `StopDiscovery`: fica armada até o BlueZ confirmar que parou | Um start confirmado depois do fechamento da página ficava ligado (áudio A2DP engasga) |
| Scan não morre | Timer religa a descoberta enquanto o painel está aberto | Limite de 5 tentativas desde a abertura |
| Lista limpa | Esconde dispositivo sem nome, ou cujo "nome" é MAC ou UUID | Mostrava tudo |
| Nomes repetidos | Agrupa vários anúncios com o mesmo nome, expansível | Não temos |
| `Privacy = device` | Em `/etc/bluetooth/main.conf`; controle Xbox em BLE mantém o pareamento | Não temos (precisa de root; está no `system-tweaks.sh`) |
| MT7925 | Descarrega o módulo antes do desligamento | Específico de hardware |

CLI deles: `omarchy bluetooth status|scan|pair|connect|forget --json`.
