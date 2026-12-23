# pip install dmgbuild
# dmgbuild -s scripts/dmg/settings.py -D app=<path to AmysTab.app> AmysTab build/AmysTab-<version>.dmg
import unicodedata

# Finder looks names up in decomposed form
applications = unicodedata.normalize("NFD", "Ứng dụng")
files = [defines["app"]]
symlinks = {applications: "/Applications"}
icon = "scripts/dmg/volume.icns"
background = "scripts/dmg/background.png"
format = "UDZO"
filesystem = "HFS+"
window_rect = ((300, 300), (640, 448))
default_view = "icon-view"
icon_size = 112
text_size = 13
icon_locations = {"AmysTab.app": (170, 215), applications: (470, 215)}
show_toolbar = show_sidebar = show_status_bar = show_pathbar = show_tab_view = False
