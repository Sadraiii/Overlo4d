"""Temporary: copies the real widget and Watch views into two throwaway apps for screenshots."""
import pathlib, re, shutil

out = pathlib.Path("shots-build")
phone, watch = out / "phone", out / "watch"
phone.mkdir(parents=True)
watch.mkdir(parents=True)


def copy(source, folder):
    text = pathlib.Path(source).read_text()
    text = text.replace("@Environment(\\.widgetFamily)", "@Environment(\\.shotFamily)")
    text = re.sub(r"^private struct", "struct", text, flags=re.M)
    name = pathlib.Path(source).name
    if name == "Overlo4dWidgets.swift":
        text = re.sub(r"@main\nstruct Overlo4dWidgets.*?(?=/// Small grey)", "", text, flags=re.S)
    if name == "WorkoutLiveActivity.swift":
        text = re.sub(r"struct WorkoutLiveActivity: Widget.*?(?=extension WorkoutActivityPhase)", "", text, flags=re.S)
        text = text.replace("ActivityViewContext<WorkoutActivityAttributes>", "ShotContext")
    if name == "WatchModel.swift":
        text = text.replace("if session != nil { recorder.start() }", "")
    if name == "Overlo4dComplication.swift":
        text = text.replace("@main\n", "")
    (folder / name).write_text(text)


for source in pathlib.Path("Sources/Overlo4dWidget").glob("*.swift"):
    if source.name != "Controls.swift":
        copy(source, phone)
for source in pathlib.Path("Sources/Overlo4dWatch").glob("*.swift"):
    if source.name != "Overlo4dWatchApp.swift":
        copy(source, watch)
copy("Sources/Overlo4dWatchWidget/Overlo4dComplication.swift", watch)
shutil.copy("scripts/shots/PhoneApp.swift", phone)
shutil.copy("scripts/shots/WatchApp.swift", watch)
for folder in (phone, watch):
    shutil.copy("scripts/shots/Common.swift", folder)
