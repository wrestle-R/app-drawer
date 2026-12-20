# App drawer

The ii overview shows dock pins and quick launches. Choose All apps to browse the grid, or type to search.

Use the matching dots-hyprland fork. Its personal installer already includes the drawer. For a separate install or upgrade, apply the fork's clipboard integration first. It supplies the search rows, desktop launcher and picker sessions this version uses.

From the dots-hyprland checkout, check your installed shell and apply the integration.

```sh
python3 dots/.config/hypr/custom/clipboard/customizations.py check
python3 dots/.config/hypr/custom/clipboard/customizations.py install
```

Then run these commands from the app-drawer checkout.

```sh
python3 install.py
python3 install.py --apply
```

The first command previews changes. Both installers stop on unfamiliar QML. Keep any local edits and reconcile them before retrying.
