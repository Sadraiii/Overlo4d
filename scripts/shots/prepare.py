"""Temporary: copies the real share card and notification sources into a throwaway app."""
import pathlib, shutil

out = pathlib.Path("shots-build")
out.mkdir()
model = pathlib.Path("Sources/Overlo4d/Share/ShareModel.swift").read_text()
# The builders below this line read the app's stores; the pictures use sample content instead.
(out / "ShareModel.swift").write_text(model[:model.index("extension ShareModel {")])
shutil.copy("Sources/Overlo4d/Share/ShareCards.swift", out)
shutil.copy("Sources/Overlo4d/Notifications/NotificationDelegate.swift", out)
