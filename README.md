# JNR Menu for SketchUp

Puts the menus of all JNR plugins under one **Extensions > JNR** entry, and updates the
plugins from GitHub.

## What it does

- **One menu.** Every installed JNR plugin keeps its own submenu, inside **Extensions > JNR**.
  Toolbars, right-click menus and the menus of other extensions stay as they are.
- **Check for Updates** lists the JNR plugins with the version you have, the version on
  GitHub and whether it is up to date. **Update** installs the newer one.

| Status | Meaning |
|---|---|
| Up to date | You have the version that is on GitHub |
| Update available | GitHub has a newer version |
| Yours is newer | Your version is newer than the one on GitHub, and is left alone |
| Not on GitHub | The plugin has no public repository, so it cannot be updated from here |
| Restart SketchUp | The new version is installed and works after a restart |

Each download is checked before it is installed: it has to be complete, the right plugin
and the right version.

## Install

1. Download `dist/jnr00_menu_1.1.0.rbz`.
2. In SketchUp, open **Extension Manager > Install Extension** and choose the file.
3. Restart SketchUp and open **Extensions > JNR**.

The extension is not signed. If it does not load, change the loading policy with the gear
icon in Extension Manager.

To get the separate menus back, turn off JNR Menu in Extension Manager and restart.

## Good to know

- SketchUp ties keyboard shortcuts to a command's place in the menu, so shortcuts for JNR
  commands may have to be set again.
- Made for SketchUp 2017 and newer. Used in SketchUp Pro 2020 on Windows. Mac is untested.

## For developers

SketchUp cannot move a menu once it exists. So JNR Menu loads before the other JNR plugins
(that is what the `00` in the file name is for) and hands them the JNR submenu when they
ask for the Extensions menu.

A plugin joins the menu when its file name starts with `jnr`. Others are named in `MEMBERS`
in `jnr00_menu/main.rb`.

For updates, a repository under `junaramaro` needs:

- the loader file at the top level, with a line such as `VERSION = '1.1.0'`
- the installer at `dist/<plugin>_<version>.rbz`, such as `dist/jnr00_menu_1.1.0.rbz`

The repository has the plugin's name with `-` for `_`. Exceptions are listed in `REPOS` in
`jnr00_menu/updates.rb`.

To build the installer, zip `jnr00_menu.rb` and the `jnr00_menu` folder together and rename
the file to `.rbz`.

## License

Apache License 2.0. See [LICENSE](LICENSE).

Not affiliated with Trimble. SketchUp is a trademark of Trimble.
