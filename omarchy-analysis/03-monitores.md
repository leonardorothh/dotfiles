# Monitores, tampa e brilho

Arquivos deles: `shell/plugins/panels/monitor/`, `bin/omarchy-hyprland-monitor-*`,
`bin/omarchy-system-lid-*`, `bin/omarchy-brightness-*`.
Nossos: `services/Displays.qml`, `services/DisplayLogic.js`, `hypr/lua/lib/displays.lua`,
`services/DdcBrightness.qml`.

## Onde estamos no mesmo nível ou à frente
Perfil por **conjunto** de telas identificado por marca/modelo/serial, confirmação com reversão
automática, popup de projeção (espelhar, estender, só externa, só interna), identificar telas,
clamshell, resgate quando nenhuma tela mostra imagem, brilho DDC.

## Coisas deles que valem a pena

| Item | Como eles fazem | Para nós |
|---|---|---|
| Monitor sem modo (0x0) | Um monitor desligado no boot entrega EDID parcial e fica preto sem gerar evento. Eles recarregam o Hyprland com intervalo crescente (3 s até 60 s) enquanto houver `width == 0` | Adotado nesta sessão, com número limitado de tentativas |
| Observador de tampa | Escuta o `logind` (resume, troca de tampa) além do switch do Hyprland, com varredura de segurança a cada 60 s | O nosso usa o switch e lê o estado no start. Vigiar `PrepareForSleep` é um extra possível |
| Travar ao fechar a tampa | Travam no fechamento, sem esperar o `PrepareForSleep` | Temos ação de tampa configurável + `hypridle` antes de dormir |
| Escalas limpas | Arredondam para um divisor de `gcd(w*120, h*120)` | Oferecemos só escalas que dão tamanho lógico inteiro |
| Nomes validados | Só `[A-Za-z0-9._-]` entra em Lua gerada | Passamos um JSON por arquivo, sem montar Lua com nomes |
| Histórico de escala | Log de quem mudou a escala | Não precisa |
| Texto maior (`display-text-size`) | Um valor único para shell, GTK e terminal | Temos escala de fonte do shell; unificar GTK + kitty é uma melhoria |
| Workspaces por monitor | 1 a 10 em cada tela, lembrando o dono | Não temos; é preferência de uso |
| Brilho Apple/ASUS | HID próprio | Específico de hardware |

## Cuidado: o que não copiar
`GDK_SCALE=2` assumido por padrão e corrigido depois. Contraria o seu item "não deixar
configuração específica de hardware".
