# Apps padrão e pré-instalados do Omarchy

Data: 2026-12-07. Fonte: tag `v4.6.0` de `github.com/basecamp/omarchy` (`install/omarchy-base.packages`,
`default/applications/mimeapps.list`, `default/hypr/bindings/applications.lua`). Lista só o que o usuário vê
ou usa: drivers, bibliotecas, fontes e dependências ficaram de fora.

## Apps padrão (o que cada atalho abre)

| Função | App padrão | Atalho |
|---|---|---|
| Terminal | `foot` (via `xdg-terminal-exec`) | SUPER+Enter |
| Navegador | `google-chrome` (http/https) | SUPER+SHIFT+Enter |
| Gerenciador de arquivos | `folio` (`inode/directory`) | SUPER+SHIFT+F |
| Editor | `nvim` (via `omarchy-nvim`); troca por `omarchy default editor` | SUPER+SHIFT+N |
| Imagens, vídeo e áudio | `omaview` (app deles) | n/d |
| PDF | `papers` (`org.gnome.Papers`) | n/d |
| Markdown | `omawrite` (app deles) | SUPER+SHIFT+W |
| E-mail (`mailto`) | HEY (webapp) | n/d |
| Calculadora | `omacalc` (app deles) | SUPER+SHIFT+Q |
| Música (TUI) | `cliamp` | SUPER+SHIFT+ALT+M |
| Notas | `obsidian` | SUPER+SHIFT+O |
| Senhas | 1Password (webapp/launcher) | SUPER+SHIFT+/ |
| Multiplexador de terminal | `tmux` e `herdr` | SUPER+ALT+Enter, SUPER+CTRL+Enter |

## Já vem instalado (`omarchy-base.packages`)

- **Terminal e shell:** foot, tmux, herdr, starship, zoxide, fzf, eza, bat, fd, ripgrep, tldr, lazygit, btop, fastfetch, gum, yt-dlp, mise.
- **Apps gráficos:** google-chrome, folio, libreoffice-fresh, obsidian, pinta, papers, localsend, gnome-disk-utility, system-config-printer.
- **Apps deles:** omacalc, omacut, omaview, omawrite, omasnap, omarchy-screensaver, owe (wallpaper de vídeo).
- **IA e ditado:** superwhisper-bin, pi-coding-agent, playwright-cli, omarchy-local-ai.
- **Desktop:** hyprland, quickshell, uwsm, greetd, hyprpicker, hyprsunset, hyprland-preview-share-picker, wl-clipboard, wtype, sway.
- **Captura:** grim, slurp, gpu-screen-recorder, tesseract (OCR), zbar, qrencode.
- **Áudio, rede e energia:** wireplumber, pamixer, alsa-utils, networkmanager, bluez, avahi, brightnessctl, ddcutil, power-profiles-daemon.
- **Segurança e sistema:** ufw, gnome-keyring, polkit, plymouth, limine e snapper, docker, podman.
- **Dev:** nodejs, ruby, uv, docker, podman, mariadb-libs, dotnet-runtime, cmake, git.
- **Input:** fcitx5 (chinês, japonês e coreano).
- **Webapps (atalhos de navegador, não pacotes):** ChatGPT, Discord, HEY, Netflix, Spotify, WhatsApp, X, YouTube, Zoom, Google Maps, Google Photos, Google Messages, Google Contacts, Basecamp, entre outros.

## Para o Atol

- Navegador: o Omarchy usa Chrome; o Atol usa Brave (também Chromium).
- Arquivos: `folio` é pacote deles; o equivalente no Atol é o Nautilus.
- `omaview`, `omawrite` e `omacalc` não existem fora do Omarchy. O Atol já tem a calculadora no launcher.
- Candidatos à lista mínima de pacotes: `papers` (PDF), um visualizador de imagem e vídeo (`mpv` ou similar), `pinta`.

## Decisão do Atol (2026-12-07)

| Função | App | Pacote |
|---|---|---|
| Terminal | kitty | `kitty` |
| Navegador | Brave Origin | `brave-origin-bin` (AUR) |
| Arquivos | Nautilus | `nautilus` |
| Imagens | Loupe | `loupe` |
| PDF | Papers | `papers` |
| Vídeo e áudio | mpv | `mpv` |
| Texto, código e scripts | Mousepad | `mousepad` |

- Brave Origin: o script oficial (`dl.brave.com/install.sh`, `FLAVOR=origin`) só chama um helper do AUR no
  Arch. O instalador do Atol deve garantir um helper e instalar `brave-origin-bin` direto.
- Markdown abre no Mousepad no padrão do Atol (o Obsidian não faz parte dele).
- Links `mailto:` abrem no Brave Origin. Para escrever o e-mail, o webmail precisa ser registrado como handler no navegador.
- Os handlers são definidos pela migração `1796570000-default-apps.sh`, que não troca o que o usuário já definiu.
- O botão "Editar" das capturas de tela abre o Gradia (`gradia`), no lugar do `satty`.
- Em aberto para a lista mínima de pacotes: LibreOffice.
