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

## Próximo passo (do usuário)

Verificar esta lista e definir os apps padrão do Atol. Depois: pôr as escolhas em
`rice/.config/rice/defaults/apps.json` (hoje só `terminal`, `fileManager`, `browser`), ligar os handlers de
mime que o Atol vai definir (hoje só `inode/directory`) e alimentar a lista mínima de pacotes.
