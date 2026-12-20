"""Run from the repository root via Tools/package.sh with dmgbuild 1.6.5."""
format = "UDZO"
files = ["MyBuds.app"]
symlinks = {"Applications": "/Applications"}
window_rect = ((180, 140), (600, 334))
background = ".build/installer.png"
icon_size = 108
text_size = 14
icon_locations = {"MyBuds.app": (151, 190), "Applications": (449, 190)}
