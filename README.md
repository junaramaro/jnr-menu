# JNR Menu for SketchUp

Puts the menus of all JNR plugins under one **Extensions > JNR** entry, and updates the
plugins, adds new ones and turns them on or off.

![Drawing of the Extensions menu. Before, nine JNR entries are spread between other extensions. With JNR Menu, one JNR entry opens a submenu that holds them all](docs/images/menu.png)

## What it does

- **One menu.** Every installed JNR plugin keeps its own submenu, inside **Extensions > JNR**.
  Toolbars, right-click menus and the menus of other extensions stay as they are.
- **Check for Updates** lists the JNR plugins with the version you have, the version on
  GitHub and whether it is up to date. **Update** installs the newer one.
- **New plugins.** JNR plugins on GitHub that you don't have are listed too, with an
  **Install** button.
- **What's new** shows what changed in a version before you install it.
- **At startup** it looks for updates by itself, and opens only for a new version.
- **On and off.** A switch for each plugin, and a link to its page on GitHub.

## The menu

```mermaid
flowchart LR
  E[Extensions] --> J[JNR]
  J --> U[Check for Updates...]
  J --> A[JNR Align & Distribute]
  J --> D[Solid Doctor]
  J --> S[JNR Stair and Railing]
  J --> T[JNR Text Editor]
  J --> X[JNR Trim & Extend]
  J --> B[JNRAMRSU]
  J --> BH[JNRAMRSU help]
  J --> BB[JNRAMRSU BIM]
  J --> V[Site Survey Tools]
```

Only the plugins you have installed are shown.

## Updates

Open **Extensions > JNR > Check for Updates**. This example has one update waiting:

![The JNR Updates window: a list of plugins with installed version, GitHub version, status and an Update button, which is grey where there is nothing to install](docs/images/updates.png)

After an update the window says to restart SketchUp:

![The same window after the update, with Site Survey Tools marked Restart SketchUp](docs/images/updates-restart.png)

A plugin you don't have yet is at the end of the list, with **Install**. **Update all**
leaves it alone:

![The window with Solid Doctor at the end, marked Not installed, and an Install button](docs/images/updates-new.png)

### At startup

Shortly after SketchUp starts, JNR Menu looks for updates in the background. The window opens
only when a plugin that is turned on has a new version: once for each version, and again
after a week if you have not installed it. New plugins and a missing internet connection do
not open it. To stop this, clear **Tell me about updates when SketchUp starts** at the bottom
of the window.

### What's new

**What's new** shows the changes in every version after yours, or in the newest version when
you are up to date.

![The window with the changes of Site Survey Tools 4.6.0 opened under its row](docs/images/updates-changes.png)

### On and off

Turning a plugin on works at once. Turning it off works after a restart, because SketchUp
cannot take out a plugin that is running. A plugin that is off stays installed, and stays
off when you update it. JNR Menu itself can only be turned off in Extension Manager.

![The window with JNRAMRSU off, and JNR Align & Distribute marked Turns off when SketchUp restarts](docs/images/updates-off.png)

| Status | Meaning |
|---|---|
| Up to date | You have the version that is on GitHub |
| Update available | GitHub has a newer version |
| Yours is newer | Your version is newer than the one on GitHub, and is left alone |
| Not on GitHub | The plugin has no public repository, so it cannot be updated from here |
| Not installed | A JNR plugin on GitHub that you don't have |
| Needs newer SketchUp | The new version does not work in your SketchUp, so it is not installed |
| Restart SketchUp | The new version is installed and works after a restart |

Each download is checked before it is installed: it has to be complete, the right plugin
and the right version. If installing fails, your old version is put back.

```mermaid
flowchart TD
  A([Check for Updates]) --> B{Is the plugin<br/>on GitHub?}
  B -- no --> C[Not on GitHub<br/>Update is grey]
  B -- yes --> D{Is GitHub newer?}
  D -- no --> E[Nothing to install<br/>Update is grey]
  D -- yes --> F[Click Update]
  F --> G{Is the download complete,<br/>the right plugin and version?}
  G -- no --> H[Nothing is changed<br/>and you are told why]
  G -- yes --> K{Are all files<br/>in place?}
  K -- no --> L[Your old version<br/>is put back]
  K -- yes --> I[Installed]
  I --> J([Restart SketchUp])
```

## Install

1. Download `dist/jnr00_menu_1.4.0.rbz`.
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

- the loader file at the top level, with a line such as `VERSION = '1.4.0'`
- the installer at `dist/<plugin>_<version>.rbz`, such as `dist/jnr00_menu_1.4.0.rbz`

**What's new** comes from the release notes, for releases with a tag such as `v1.3.0`. Parts
on installing and testing are left out. A version without notes is described by its commits,
such as `1.3.0: what changed`.

A plugin that needs a newer SketchUp says so in its loader file, with a line such as
`if Sketchup.version.to_i < 20`. JNR Menu then does not offer it to older versions.

The repository has the plugin's name with `-` for `_`. Exceptions are listed in `REPOS` in
`jnr00_menu/updates.rb`. A public repository that follows this is offered as a new plugin
to everyone who does not have it. Forks and archived repositories are left out.

To build the installer, zip `jnr00_menu.rb` and the `jnr00_menu` folder together and rename
the file to `.rbz`.

## License

Apache License 2.0. See [LICENSE](LICENSE).

Not affiliated with Trimble. SketchUp is a trademark of Trimble.
