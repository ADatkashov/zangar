"""DEV check of the profile photo through the real UI: pick a generated picture in the system picker, then remove it.

Unlike dev_client_tour this writes to the synthetic account, and puts it back. [h] is the capture script module.
"""
import struct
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


def _pick(h):
    for _ in range(20):
        node = thumbnail(_whole_screen(h))
        if node is not None:
            h.tap(node)
            time.sleep(3)
            return
        time.sleep(2)
    raise RuntimeError("the system picker showed no picture")


def run(h, package, output):
    with tempfile.TemporaryDirectory() as folder:
        local = Path(folder) / "zangar-avatar.png"
        local.write_bytes(picture())
        h.adb("push", str(local), PICTURE)
    h.adb("shell", "content", "call", "--uri", "content://media", "--method", "scan_file", "--arg", PICTURE)
    tour = Tour(h, package, output)
    try:
        tour.tab("Профиль")
        tour.open("Изменить фото")
        tour.expect("Выбрать из галереи", "photo-choices")
        tour.open("Выбрать из галереи")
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
