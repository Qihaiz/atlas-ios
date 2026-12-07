#!/usr/bin/env python3
"""Verify exported, named XCTest screenshot evidence exists for each lane."""
import argparse
import hashlib
import json
from pathlib import Path
import re
import struct
import sys
import zlib

PNG_SIGNATURE = b"\x89PNG\r\n\x1a\n"
MAX_PNG_BYTES = 64 * 1024 * 1024
MAX_PIXELS = 16_000_000
MAX_SCANLINE_BYTES = 128 * 1024 * 1024
EXPORTED_CAPTURE_NAME = re.compile(
    r"(?P<name>.+)_[0-9]+_[0-9A-Fa-f]{8}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{12}\.png"
)


def validate_png(path):
    """Validate the complete static image stream, not just its signature.

    PNG critical chunks, CRCs and filtered scanlines follow https://www.w3.org/TR/png/.
    The pixel checks support grayscale, truecolor, indexed color and Adam7.
    This verifies image integrity, not that the depicted UI is correct.
    """
    path = Path(path)
    if path.is_symlink() or not path.is_file() or path.stat().st_size > MAX_PNG_BYTES:
        raise ValueError("PNG file is missing, a symlink, or exceeds the size limit")
    data = path.read_bytes()
    if not data.startswith(PNG_SIGNATURE):
        raise ValueError("PNG signature is missing")
    offset, header, palette = 8, None, None
    image_data = bytearray()
    idat_started = idat_ended = ended = False
    while offset < len(data):
        if len(data) - offset < 12:
            raise ValueError("Truncated PNG chunk")
        size, kind = struct.unpack_from(">I4s", data, offset)
        end = offset + 12 + size
        if size > 0x7FFFFFFF or end > len(data):
            raise ValueError("PNG chunk length exceeds the file")
        if any(not (65 <= value <= 90 or 97 <= value <= 122) for value in kind) or kind[2] & 32:
            raise ValueError("Invalid PNG chunk type")
        payload = data[offset + 8:end - 4]
        crc = struct.unpack_from(">I", data, end - 4)[0]
        if zlib.crc32(kind + payload) & 0xFFFFFFFF != crc:
            raise ValueError("PNG chunk CRC mismatch")
        if header is None and kind != b"IHDR":
            raise ValueError("IHDR must be the first PNG chunk")
        if idat_started and kind != b"IDAT":
            idat_ended = True
        if kind == b"IHDR":
            if header is not None or size != 13:
                raise ValueError("Invalid or repeated PNG header")
            header = struct.unpack(">IIBBBBB", payload)
            width, height, depth, color, compression, filtering, interlace = header
            allowed_depths = {0: (1, 2, 4, 8, 16), 2: (8, 16), 3: (1, 2, 4, 8), 4: (8, 16), 6: (8, 16)}
            if not width or not height or width > 0x7FFFFFFF or height > 0x7FFFFFFF or width * height > MAX_PIXELS:
                raise ValueError("PNG dimensions exceed the supported screenshot limits")
            if depth not in allowed_depths.get(color, ()) or compression != 0 or filtering != 0 or interlace not in (0, 1):
                raise ValueError("Unsupported PNG image encoding")
        elif kind == b"PLTE":
            if palette is not None or idat_started or color in (0, 4) or not size or size % 3 or size > 768:
                raise ValueError("Invalid PNG palette")
            palette = size // 3
            if color == 3 and palette > 1 << depth:
                raise ValueError("PNG palette exceeds the indexed bit depth")
        elif kind == b"IDAT":
            if idat_ended or (color == 3 and palette is None):
                raise ValueError("Nonconsecutive IDAT chunks or missing PNG palette")
            idat_started = True
            image_data.extend(payload)
        elif kind == b"IEND":
            if size or not idat_started or end != len(data):
                raise ValueError("Invalid PNG end marker or trailing file data")
            ended = True
        elif kind[0] & 32 == 0:
            raise ValueError("Unsupported critical PNG chunk")
        offset = end
    if header is None or not ended or not image_data:
        raise ValueError("PNG header, image data or end marker is missing")

    channels = {0: 1, 2: 3, 3: 1, 4: 2, 6: 4}[color]
    passes = [(0, 0, 1, 1)] if interlace == 0 else [
        (0, 0, 8, 8), (4, 0, 8, 8), (0, 4, 4, 8), (2, 0, 4, 4),
        (0, 2, 2, 4), (1, 0, 2, 2), (0, 1, 1, 2),
    ]
    rows = []
    for x, y, dx, dy in passes:
        pass_width = max(0, (width - x + dx - 1) // dx)
        pass_height = max(0, (height - y + dy - 1) // dy)
        if pass_width and pass_height:
            row_bytes = (pass_width * channels * depth + 7) // 8
            rows.append((pass_width, pass_height, row_bytes))
    expected = sum(height * (row_bytes + 1) for _, height, row_bytes in rows)
    if expected > MAX_SCANLINE_BYTES:
        raise ValueError("PNG decoded image exceeds the size limit")
    try:
        decoder = zlib.decompressobj()
        pixels = decoder.decompress(bytes(image_data), expected + 1)
    except zlib.error as error:
        raise ValueError("PNG image data cannot be decompressed") from error
    if not decoder.eof or decoder.unconsumed_tail or len(pixels) != expected:
        raise ValueError("PNG image data is incomplete or has the wrong scanline size")
    cursor = 0
    for pass_width, pass_height, row_bytes in rows:
        previous = bytearray(row_bytes)
        for _ in range(pass_height):
            method = pixels[cursor]
            if method > 4:
                raise ValueError("Invalid PNG scanline filter")
            cursor += 1
            if color == 3:
                # An indexed image also needs every reconstructed index within PLTE.
                row = bytearray(pixels[cursor:cursor + row_bytes])
                for index in range(row_bytes):
                    left = row[index - 1] if index else 0
                    above = previous[index]
                    upper_left = previous[index - 1] if index else 0
                    if method == 1:
                        prediction = left
                    elif method == 2:
                        prediction = above
                    elif method == 3:
                        prediction = (left + above) // 2
                    elif method == 4:
                        estimate = left + above - upper_left
                        distances = (abs(estimate - left), abs(estimate - above), abs(estimate - upper_left))
                        prediction = (left, above, upper_left)[distances.index(min(distances))]
                    else:
                        prediction = 0
                    row[index] = (row[index] + prediction) & 255
                for index in range(pass_width):
                    sample = (row[index * depth // 8] >> (8 - depth - index * depth % 8)) & ((1 << depth) - 1)
                    if sample >= palette:
                        raise ValueError("PNG pixel refers to a missing palette entry")
                previous = row
            cursor += row_bytes
    return {"width": width, "height": height, "bytes": len(data), "sha256": hashlib.sha256(data).hexdigest()}


def check(directory, required):
    root = Path(directory)
    pngs = sorted(root.rglob("*.png"))
    issues = []
    if not pngs:
        issues.append("No PNG attachments exported from XCTest result")
    images = {}
    for path in pngs:
        try:
            images[str(path.relative_to(root))] = validate_png(path)
        except (OSError, ValueError) as error:
            issues.append("Invalid PNG attachment: " + path.name + " (" + str(error) + ")")

    # This exact structure and name suffix were inspected in Xcode 26.6's actual
    # export from run 47687856713, artifact 16004073484. Unknown layouts fail closed.
    manifest_path = root / "manifest.json"
    try:
        if manifest_path.is_symlink():
            raise ValueError("manifest is a symlink")
        manifest = json.loads(manifest_path.read_text())
        if not isinstance(manifest, list):
            raise ValueError("manifest root is not a list")
    except (OSError, ValueError) as error:
        issues.append("Missing or invalid xcresult attachment manifest: " + str(error))
        manifest = []

    captures = {name: [] for name in required}
    referenced_files = set()
    for entry in manifest:
        if not isinstance(entry, dict) or not isinstance(entry.get("testIdentifier"), str) or not entry["testIdentifier"] or not isinstance(entry.get("attachments"), list):
            issues.append("Invalid test entry in xcresult attachment manifest")
            continue
        for attachment in entry["attachments"]:
            if not isinstance(attachment, dict) or not isinstance(attachment.get("exportedFileName"), str) or not isinstance(attachment.get("suggestedHumanReadableName"), str):
                issues.append("Invalid attachment entry in xcresult manifest")
                continue
            filename = attachment["exportedFileName"]
            if not filename.endswith(".png"):
                continue
            if Path(filename).name != filename or "\\" in filename or filename in (".", ".."):
                issues.append("Unsafe PNG attachment path in xcresult manifest")
                continue
            if filename in referenced_files:
                issues.append("PNG attachment is referenced more than once: " + filename)
                continue
            referenced_files.add(filename)
            if filename not in images:
                issues.append("Manifest PNG attachment is missing or invalid: " + filename)
                continue
            name_match = EXPORTED_CAPTURE_NAME.fullmatch(attachment["suggestedHumanReadableName"])
            if name_match and name_match["name"] in captures:
                captures[name_match["name"]].append({
                    "file": filename,
                    "test_identifier": entry["testIdentifier"],
                    "suggested_name": attachment["suggestedHumanReadableName"],
                    **images[filename],
                })
    for marker, matches in captures.items():
        if not matches:
            issues.append("Missing named XCTest screenshot bound to a valid PNG: " + marker)
        elif len(matches) != 1:
            issues.append("Named XCTest screenshot has ambiguous attachments: " + marker)
    return {
        "status": "passed" if not issues else "failed",
        "png_count": len(images), "required": required,
        "captures": captures, "issues": issues,
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--directory", required=True)
    parser.add_argument("--compact", action="store_true")
    parser.add_argument("--output", required=True)
    args = parser.parse_args()
    record_markers = ["atlas-records-search", "atlas-records-filter-empty", "atlas-records-name-sort"]
    markers = ["atlas-large-text-editor", "atlas-large-data-search"] + record_markers if args.compact else [
        "atlas-empty-home", "atlas-name-only-account", "atlas-name-only-asset",
        "atlas-linked-identity", "atlas-delete-undo", "atlas-relaunch-records",
        "atlas-large-text-editor", "atlas-large-data-search",
        "atlas-relationships-without-identity", "atlas-nested-delete-undo",
        "atlas-node-delete-middle", "atlas-nodes-empty-after-relaunch",
        "atlas-progressive-long-notes", "atlas-classified-note-relaunch",
        "atlas-inline-phone-relaunch", "atlas-duplicate-accounts-kept",
        "atlas-identity-edit-relaunch", "atlas-platform-color-preserved",
        "atlas-masked-search", "atlas-masked-relationships", "atlas-sixty-contact-wallet",
        "atlas-save-failure-visible", "atlas-save-failure-draft-preserved", "atlas-save-retry-relaunch-detail",
        "atlas-platform-library-save-failure", "atlas-platform-library-retry-relaunch",
        "atlas-account-long-note-end", "atlas-platform-long-note-end", "atlas-contact-long-note-end",
        "atlas-masked-unlabelled-overview", "atlas-masked-asset-detail", "atlas-masked-asset-account-menu",
        "atlas-masked-subscription-payment-card",
        "atlas-credential-preserved-relaunch", "atlas-credential-cleared-relaunch",
        "atlas-dirty-draft-after-gestures",
        "atlas-suggestion-unaccepted-note", "atlas-suggestion-domain-relaunch",
        "atlas-suggestions-discarded-relaunch",
    ] + record_markers
    report = check(args.directory, markers)
    Path(args.output).write_text(json.dumps(report, indent=2) + "\n")
    print(json.dumps(report, indent=2))
    return 0 if report["status"] == "passed" else 1


if __name__ == "__main__":
    sys.exit(main())
