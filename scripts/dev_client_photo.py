"""DEV check of the profile photo through the real UI: pick a generated picture in the system picker, then remove it.

Unlike dev_client_tour this writes to the synthetic account, and puts it back. [h] is the capture script module.
"""
import re
import struct
from io import BytesIO
import tempfile
import time
import zlib
from pathlib import Path
from xml.etree import ElementTree

from dev_client_tour import Tour

PICTURE = "/sdcard/Pictures/zangar-avatar.png"
DUMP = "/data/local/tmp/zangar-picker-ui.xml"


def picture(size=640):
    """A two-colour PNG, so the avatar is recognisable on the screenshot."""
    def chunk(kind, data):
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))

    rows = b"".join(b"\x00" + (b"\x1f\x9d\x55" if y < size // 2 else b"\xf2\xb7\x05") * size for y in range(size))
    header = struct.pack(">IIBBBBB", size, size, 8, 2, 0, 0, 0)
    return b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", header) + chunk(b"IDAT", zlib.compress(rows)) + chunk(b"IEND", b"")


def thumbnail(tree):
    """First picture of the system photo picker (another package, so the whole tree is searched)."""
    for node in tree:
        described = node.get("content-desc", "").startswith(("Photo taken", "Фото сделано"))
        if described or node.get("resource-id", "").endswith("icon_thumbnail"):
            return node
    return None


def _whole_screen(h):
    try:
        h.adb("shell", "uiautomator", "dump", DUMP)
        return list(ElementTree.fromstring(h.adb("exec-out", "cat", DUMP)).iter("node"))
    except (RuntimeError, ElementTree.ParseError):
        return []


def _pid(h, package):
    rows = h.adb("shell", "ps", "-A", "-o", "PID,NAME").decode().splitlines()
    if not rows or rows[0].split() != ["PID", "NAME"]:
        raise RuntimeError("cannot determine emulator process state")
    return next((parts[0] for line in rows[1:] if len(parts := line.split()) == 2 and parts[1] == package), None)


def _interrupt(h, package):
    # Only kill the background DEV app, never the system picker or the task
    # carrying its result. A new Activity alone does not prove process death.
    if package != "kz.zangar.zangar_client":
        raise ValueError("expected the DEV Client")
    before = _pid(h, package)
    if not before:
        raise RuntimeError("missing original Client process")
    h.adb("shell", "am", "kill", "--user", "current", package)
    for _ in range(10):
        if _pid(h, package) is None:
            return before
        time.sleep(1)
    raise RuntimeError("Android kept the Client process alive")


def _pick(h, interrupt=None):
    for _ in range(20):
        node = thumbnail(_whole_screen(h))
        if node is not None:
            old = _interrupt(h, interrupt) if interrupt else None
            h.tap(node)
            time.sleep(3)
            return old
        time.sleep(2)
    raise RuntimeError("the system picker showed no picture")


def _avatar(h, package):
    """Use only the profile avatar bounds. Never store pixels outside the guarded DEV tour."""
    from PIL import Image

    node = h.wait_for(package, lambda tree: h.containing(tree, "Изменить фото"), "profile avatar")
    bounds = tuple(map(int, re.findall(r"\d+", node.get("bounds", ""))))
    if len(bounds) != 4 or bounds[2] <= bounds[0] or bounds[3] <= bounds[1]:
        raise RuntimeError("missing avatar bounds")
    time.sleep(2)
    with Image.open(BytesIO(h.screenshot())) as screen:
        return screen.crop(bounds).convert("RGB").resize((32, 32)).tobytes()


def _recover(h, package, tour, before, had_avatar):
    old = _pick(h, interrupt=package)
    h.wait_for(package, lambda tree: h.signed_in(tree, "client"), "restored Client after photo selection", 100)
    current = _pid(h, package)
    if not current or old == current:
        raise RuntimeError("no new Client process after selection")
    tour.tab("Профиль")
    tour.open("Изменить фото")
    tour.open("Выбрать из галереи")
    tour.expect("Прикрепить ранее выбранные фото здесь?", "photo-recovery-confirmation")
    tour.back()
    if _avatar(h, package) != before:
        raise RuntimeError("avatar appearance changed after cancellation")
    tour.open("Изменить фото")
    tour.expect("Выбрать из галереи", "photo-recovery-cancelled")
    if (h.containing(h.nodes(package), "Удалить фото") is not None) != had_avatar:
        raise RuntimeError("avatar state changed after cancellation")
    tour.back()
    print("Verified Client process death, recovery prompt and cancellation", flush=True)


def run(h, package, output, recovery=False):
    with tempfile.TemporaryDirectory() as folder:
        local = Path(folder) / "zangar-avatar.png"
        local.write_bytes(picture())
        h.adb("push", str(local), PICTURE)
    h.adb("shell", "content", "call", "--uri", "content://media", "--method", "scan_file", "--arg", PICTURE)
    tour = Tour(h, package, output)
    try:
        tour.tab("Профиль")
        before = _avatar(h, package) if recovery else None
        tour.open("Изменить фото")
        tour.expect("Выбрать из галереи", "photo-choices")
        had_avatar = h.containing(h.nodes(package), "Удалить фото") is not None
        if had_avatar and not recovery:
            raise RuntimeError("fixture already has an avatar")
        tour.open("Выбрать из галереи")
        if recovery:
            return _recover(h, package, tour, before, had_avatar)
        _pick(h)
        # The remove choice exists only once the server has the photo: that is the proof of the upload.
        time.sleep(15)
        tour.shot("photo-uploaded")
        tour.open("Изменить фото")
        tour.expect("Удалить фото", "photo-remove-choice")
        tour.open("Удалить фото")
        time.sleep(10)
        tour.shot("photo-removed")
        tour.open("Изменить фото")
        tour.expect("Выбрать из галереи", "photo-choices-after")
        if h.containing(h.nodes(package), "Удалить фото") is not None:
            raise RuntimeError("the photo is still set after removing it")
    finally:
        h.adb("shell", "rm", "-f", PICTURE)
    print(f"Client photo: captured {len(tour.seen)} ({', '.join(tour.seen)})", flush=True)
