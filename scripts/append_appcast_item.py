#!/usr/bin/env python3
"""Append (or replace) a signed <item> in a Sparkle appcast feed.

The release workflow signs the notarized DMG with Sparkle's `sign_update`,
then calls this script to add the matching <item> to
`apps/web/public/appcast.xml`. Keeping the XML edit here (rather than inline
in the workflow) keeps it unit-testable without a real release.

Newest item is kept first. Re-running the same `--version` replaces the
existing entry instead of duplicating it, so a re-pushed tag is safe.
"""
import argparse
import os
import sys
import xml.etree.ElementTree as ET
from datetime import datetime, timezone
from email.utils import format_datetime

SPARKLE_NS = "http://www.andymatuschak.org/xml-namespaces/sparkle"
S = lambda name: f"{{{SPARKLE_NS}}}{name}"  # noqa: E731

SKELETON = f"""<?xml version="1.0" encoding="utf-8"?>
<rss version="2.0" xmlns:sparkle="{SPARKLE_NS}">
  <channel>
    <title>Znimok</title>
    <link>https://znimok.app/appcast.xml</link>
    <description>Most recent updates to Znimok.</description>
    <language>en</language>
  </channel>
</rss>
"""


def load_channel(feed_path):
    if os.path.exists(feed_path) and os.path.getsize(feed_path) > 0:
        tree = ET.parse(feed_path)
        root = tree.getroot()
    else:
        root = ET.fromstring(SKELETON)
    channel = root.find("channel")
    if channel is None:
        raise SystemExit("appcast feed has no <channel> element")
    return root, channel


def remove_existing_version(channel, version):
    for item in channel.findall("item"):
        if item.findtext(S("version")) == version:
            channel.remove(item)


def build_item(args):
    item = ET.Element("item")
    ET.SubElement(item, "title").text = args.short_version
    ET.SubElement(item, "pubDate").text = args.pub_date
    ET.SubElement(item, S("version")).text = args.version
    ET.SubElement(item, S("shortVersionString")).text = args.short_version
    ET.SubElement(item, S("minimumSystemVersion")).text = args.min_system_version
    ET.SubElement(item, "releaseNotesLink").text = args.release_notes
    enclosure = ET.SubElement(item, "enclosure")
    enclosure.set("url", args.url)
    enclosure.set("type", "application/octet-stream")
    enclosure.set("length", args.length)
    enclosure.set(S("edSignature"), args.ed_signature)
    return item


def first_item_index(channel):
    for index, child in enumerate(list(channel)):
        if child.tag == "item":
            return index
    return len(channel)


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--feed", required=True)
    parser.add_argument("--version", required=True, help="CFBundleVersion / sparkle:version")
    parser.add_argument("--short-version", required=True, help="marketing version, e.g. 0.1.0")
    parser.add_argument("--url", required=True, help="DMG enclosure URL")
    parser.add_argument("--release-notes", required=True)
    parser.add_argument("--ed-signature", required=True)
    parser.add_argument("--length", required=True)
    parser.add_argument("--min-system-version", default="14.0")
    parser.add_argument("--pub-date", default=None)
    args = parser.parse_args(argv)

    if args.pub_date is None:
        args.pub_date = format_datetime(datetime.now(timezone.utc))

    ET.register_namespace("sparkle", SPARKLE_NS)

    root, channel = load_channel(args.feed)
    remove_existing_version(channel, args.version)
    channel.insert(first_item_index(channel), build_item(args))

    tree = ET.ElementTree(root)
    ET.indent(tree, space="  ")
    tree.write(args.feed, encoding="utf-8", xml_declaration=True)
    with open(args.feed, "a", encoding="utf-8") as handle:
        handle.write("\n")


if __name__ == "__main__":
    main()
