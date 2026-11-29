# dmgbuild settings for the Nacho Combo installer window (scripts/package.sh passes the paths with -D).
# dmgbuild writes the Finder window into .DS_Store itself, so nothing here needs Finder, AppleScript or a GUI session.
# All numbers come from design/dmg/layout.json, the same file design/dmg/background.html is drawn from.
#   -D app=<path to NachoCombo.app>  -D background=<path to the multi-resolution background.tiff>  -D layout=<layout.json>
import json
import os

with open(defines["layout"], encoding="utf-8") as fp:  # noqa: F821  (`defines` is provided by dmgbuild)
    _layout = json.load(fp)

_win = _layout["window"]
_app = defines["app"]  # noqa: F821
_icons = _layout["icons"]

format = "UDZO"
filesystem = "HFS+"
files = [_app]
symlinks = {_icons["applications"]["name"]: "/Applications"}
background = defines["background"]  # noqa: F821

default_view = "icon-view"
show_status_bar = False
show_tab_view = False
show_toolbar = False
show_pathbar = False
show_sidebar = False
arrange_by = None
label_pos = "bottom"
icon_size = _layout["iconSize"]
text_size = _layout["textSize"]

# Finder's window bounds include the title bar; the picture and the icon coordinates are relative to the content.
window_rect = ((_win["x"], _win["y"]), (_win["width"], _win["height"] + _win["titleBar"]))
icon_locations = {
    os.path.basename(_app.rstrip("/")): (_icons["app"]["x"], _icons["app"]["y"]),
    _icons["applications"]["name"]: (_icons["applications"]["x"], _icons["applications"]["y"]),
}
