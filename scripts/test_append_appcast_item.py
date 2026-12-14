"""Unit tests for append_appcast_item.py.

Run: python3 -m unittest scripts/test_append_appcast_item.py
"""
import os
import subprocess
import sys
import tempfile
import unittest
import xml.etree.ElementTree as ET

HERE = os.path.dirname(os.path.abspath(__file__))
SCRIPT = os.path.join(HERE, "append_appcast_item.py")
SPARKLE_NS = "http://www.andymatuschak.org/xml-namespaces/sparkle"


def run(feed, **kwargs):
    args = [sys.executable, SCRIPT, "--feed", feed]
    for key, value in kwargs.items():
        args += ["--" + key.replace("_", "-"), value]
    result = subprocess.run(args, capture_output=True, text=True)
    if result.returncode != 0:
        raise AssertionError(f"script failed: {result.stderr}")
    return ET.parse(feed).getroot()


def items(root):
    return root.find("channel").findall("item")


DEFAULTS = dict(
    version="42",
    short_version="0.1.0",
    url="https://github.com/brickart/znimok/releases/download/v0.1.0/Znimok-v0.1.0.dmg",
    release_notes="https://github.com/brickart/znimok/releases/tag/v0.1.0",
    ed_signature="PzQgbUiwuXS+CrfO5IAgXQaiGmkTpjettxMi9uUzPIqz==",
    length="1234567",
    min_system_version="14.0",
    pub_date="Tue, 24 Jun 2026 22:59:00 +0000",
)


class AppendAppcastItemTest(unittest.TestCase):
    def setUp(self):
        self.dir = tempfile.mkdtemp()
        self.feed = os.path.join(self.dir, "appcast.xml")

    def test_creates_feed_with_single_item(self):
        root = run(self.feed, **DEFAULTS)
        self.assertEqual(root.tag, "rss")
        item_list = items(root)
        self.assertEqual(len(item_list), 1)
        item = item_list[0]
        self.assertEqual(item.findtext("title"), "0.1.0")
        self.assertEqual(item.findtext(f"{{{SPARKLE_NS}}}version"), "42")
        self.assertEqual(item.findtext(f"{{{SPARKLE_NS}}}shortVersionString"), "0.1.0")
        self.assertEqual(item.findtext(f"{{{SPARKLE_NS}}}minimumSystemVersion"), "14.0")
        self.assertEqual(item.findtext("releaseNotesLink"), DEFAULTS["release_notes"])
        enclosure = item.find("enclosure")
        self.assertEqual(enclosure.get("url"), DEFAULTS["url"])
        self.assertEqual(enclosure.get("length"), "1234567")
        self.assertEqual(enclosure.get(f"{{{SPARKLE_NS}}}edSignature"), DEFAULTS["ed_signature"])

    def test_newer_item_inserted_before_existing(self):
        run(self.feed, **DEFAULTS)
        newer = dict(DEFAULTS, version="43", short_version="0.2.0",
                     url="https://example/Znimok-v0.2.0.dmg",
                     release_notes="https://example/tag/v0.2.0")
        root = run(self.feed, **newer)
        item_list = items(root)
        self.assertEqual(len(item_list), 2)
        self.assertEqual(item_list[0].findtext(f"{{{SPARKLE_NS}}}version"), "43")
        self.assertEqual(item_list[1].findtext(f"{{{SPARKLE_NS}}}version"), "42")

    def test_rerunning_same_version_replaces_not_duplicates(self):
        run(self.feed, **DEFAULTS)
        root = run(self.feed, **dict(DEFAULTS, ed_signature="NEWSIG=="))
        item_list = items(root)
        self.assertEqual(len(item_list), 1)
        self.assertEqual(item_list[0].find("enclosure").get(f"{{{SPARKLE_NS}}}edSignature"), "NEWSIG==")

    def test_preserves_channel_metadata_when_appending(self):
        run(self.feed, **DEFAULTS)
        root = run(self.feed, **dict(DEFAULTS, version="43"))
        channel = root.find("channel")
        self.assertEqual(channel.findtext("title"), "Znimok")
        self.assertEqual(channel.findtext("language"), "en")


if __name__ == "__main__":
    unittest.main()
