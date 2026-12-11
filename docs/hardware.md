# Hardware específico

O Atol se adapta ao que encontra. Aqui ficam as correções que dependem de uma peça específica.

## Corrigidos pelo `tools/system-tweaks.sh`

Cada correção só entra se a peça existir na máquina (`sh tools/system-tweaks.sh` mostra o que
mudaria; `sudo ... --apply` aplica e `--revert` desfaz).

| Peça | Sintoma | Correção |
|---|---|---|
| Wi-Fi Realtek 8822CE | erros do driver `rtw88`, quedas de conexão | desliga a economia de energia profunda do driver |
| Wi-Fi/Bluetooth MediaTek MT7925 ou AMD RZ717 | Bluetooth some depois de reiniciar, até desligar de vez | descarrega o módulo do Bluetooth ao desligar |

## Sem suporte: o que fazer à mão

### Monitores Apple (Studio Display, Pro Display XDR)

Não aceitam o controle de brilho comum (DDC), então o controle do Atol não funciona neles. O
pacote `asdcontrol` (AUR) controla o brilho por USB e precisa de `sudo`.

### ASUS ExpertBook B9406 e Zenbook UX5406AA

O controle de brilho aceita o valor mas a tela não muda (só ligada ou apagada). O Omarchy corrige
com o parâmetro de boot `xe.enable_dpcd_backlight=1`. No Atol ele precisa ser colocado à mão na
linha de comando do kernel, no GRUB (`/etc/default/grub`, depois `grub-mkconfig`).

### Leitor de digital e chave FIDO2

Ainda não são configurados pelo Atol. A senha continua sendo a forma de autenticar.
