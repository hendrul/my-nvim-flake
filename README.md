# my-nvim-flake

Ejecuta tu configuración de LazyVim con un perfil de Neovim por cada `lazy-lock.json` distinto. El flake apunta a [hendrul/lazyvim-config](https://github.com/hendrul/lazyvim-config/tree/hendrul-main-lockfiles) y fija la revisión en `flake.lock`. No necesitas instalar Neovim globalmente ni modificar `~/.config/nvim`.

## Uso

Con Nix, `nix-command` y `flakes` habilitados, puedes abrir Neovim directamente desde GitHub.

```sh
nix run github:hendrul/my-nvim-flake
```

Si ya clonaste el repositorio, ejecuta estos comandos desde su raíz.

```sh
nix run .
nix run . -- README.md
```

Para probar otra revisión sin cambiar `flake.lock`, pasa el commit completo a `--override-input`. Este ejemplo abre la configuración que incorporó `vim-tmux-navigator`.

```sh
nix run . --override-input nvimConfig github:hendrul/lazyvim-config/b853e2a29298591b83fe41c3ba41cce6606e2b2c
```

También puedes usar una carpeta local con `init.lua` en la raíz. Cambia la ruta por la de tu configuración.

```sh
nix run . --override-input nvimConfig "path:$HOME/.config/nvim"
```

Para actualizar la revisión predeterminada a la última de la rama configurada, ejecuta `nix flake update nvimConfig` y revisa el cambio en `flake.lock`.

## Qué se conserva

- **Con lockfile**. El nombre es `nvim-<sha256>`. Nix calcula el SHA-256 de los bytes de `lazy-lock.json`. Dos commits con el mismo archivo comparten plugins, caché y estado. Un cambio de formato también cambia el hash.
- **Sin lockfile**. El nombre empieza por `nvim-src-` y depende de la ruta de la fuente en el Nix store. Si Lazy genera un lock, el lanzador lo guarda al salir y lo recupera al abrir la misma fuente.
- **En cada ejecución**. El lanzador copia la configuración a un directorio temporal con permisos de escritura. Elimina la copia al salir. Para conservar cambios en Lua o en `lazyvim.json`, edita el repositorio original.

Si el lock incluye LazyVim, el lanzador instala primero los commits fijados de Lazy y LazyVim que falten. Esto permite que Lazy descubra los plugins de la distribución antes de escribir el primer lock. Lazy gestiona las descargas restantes. El primer arranque requiere acceso a GitHub. Los parsers de Tree-sitter necesitan un compilador C. En macOS puedes usar las herramientas de línea de comandos de Xcode.

Si usas `:Lazy update`, los plugins instalados pueden cambiar. Al salir, el lanzador guarda el lock modificado en `$XDG_STATE_HOME/$NVIM_APPNAME/lazy-lock.json` (por defecto bajo `~/.local/state`). Cuando hay un lock en el repositorio, ese archivo sigue siendo la referencia del próximo arranque. Usa `:Lazy restore` al volver a abrir para restablecer las versiones o copia el lock nuevo al repositorio fuente para adoptarlas.

### Consultar el perfil dentro de Neovim

```vim
:echo $NVIM_APPNAME
:echo stdpath('data')
:echo stdpath('state')
:echo stdpath('config')
```

`NVIM_APPNAME` separa los directorios de Neovim. El código Lua se ejecuta con tus permisos. Revisa cualquier configuración externa antes de usarla.

## Comprobaciones

```sh
nix flake check --all-systems --no-build
bash tests/smoke.sh
```

El flake admite Apple Silicon y Linux en ARM64 y x86-64. Para Mac Intel usa el conjunto de paquetes [Nixpkgs 26.05](https://nixos.org/manual/nixpkgs/unstable/release-notes#x86_64-darwin-26.11), la última versión con soporte para esa plataforma.
