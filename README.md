**English** · [Polski](README.pl.md)

# App shortcuts

A honeycomb of app launchers for the [end4-pC](https://github.com/pctrade/end4-pC) desktop. Five favourites stay visible; hovering shows your colour-coded groups.

| Action | Result |
|---|---|
| hover the widget | show the groups |
| hover a group | show its apps below |
| **+** | add an app or a new group |
| left click | launch |
| hold left button | rearrange |
| drag an icon onto a group, or next to one of its apps | add it to the group |
| drag an icon onto **+** | new group with that app |
| drag an icon from a group to the main rows | take it out |
| right click a group | name, colour, icon, delete |
| right click an app | menu: move to a group or the main rows, new group, remove |

Unfolding is smooth and can be reversed halfway, and hovered cells zoom while their neighbours give way. Dragging an icon moves the whole widget (with free placement and unlocked widgets).

![Closed](docs/closed.png)

![How it works](docs/demo-en.gif)

## Install
```sh
./install.sh en
```
Restart the shell (Ctrl+Super+R) and add **App shortcuts** from the desktop widgets list.

Updating from the first version: run the same install command again. If icons are blank after a shell reload, restart the shell (Ctrl+Super+R).

## Best suited for
Linux with end4-pC.

## Tested on
- Fedora 45, Hyprland 0.57.2, quickshell-git 0.3.2, [end4-pC](https://github.com/pctrade/end4-pC)
- AMD Ryzen 7 9800X3D, Radeon RX 7900 XT/XTX, ASUS ROG STRIX X870-A GAMING WIFI
- Screen 3440x1440

## License
GPL-3.0, like end4-pC.
