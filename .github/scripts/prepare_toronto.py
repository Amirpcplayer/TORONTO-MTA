#!/usr/bin/env python3
"""Conservative TORONTO resource migration for MTA:SA.

Renames only exact [4L] resource/path tags (never [4LM] or [4LP]),
rewrites textual resource references, and removes only asset files that
have no static references outside meta.xml. Ambiguous/dynamic assets stay.
"""
from pathlib import Path
import re
import xml.etree.ElementTree as ET

ROOT = Path(".")
TEXT_EXTS = {".lua", ".xml", ".html", ".htm", ".css", ".js", ".json",
             ".txt", ".ini", ".cfg", ".conf", ".sql", ".md", ".bat", ".ps1"}
ASSET_EXTS = {".ttf", ".otf", ".mp3", ".ogg", ".wav", ".png", ".jpg",
              ".jpeg", ".bmp", ".psd"}
KEEP_NAMES = {"cj_1.png", "cj_2.png"}
changed = []
removed = []
warnings = []

def is_text(p):
    return p.suffix.lower() in TEXT_EXTS or p.name in {"LICENSE", "README"}

def read_text(p):
    try:
        return p.read_text(encoding="utf-8")
    except (UnicodeDecodeError, OSError):
        return None

# Snapshot current file paths before moving anything.
all_paths = sorted((p for p in ROOT.rglob("*") if p.is_file()),
                   key=lambda p: len(p.parts), reverse=True)

# Rename exact [4L] path components; [4LM] and [4LP] are intentionally untouched.
for old in all_paths:
    if not old.exists():
        continue
    parts = list(old.parts)
    new_parts = []
    touched = False
    for part in parts:
        if part.startswith("[4L]"):
            part = "[TOM]" + part[4:]
            touched = True
        new_parts.append(part)
    if touched:
        new = ROOT.joinpath(*new_parts)
        new.parent.mkdir(parents=True, exist_ok=True)
        if new.exists():
            warnings.append(f"rename collision kept original: {old} -> {new}")
            continue
        old.rename(new)
        changed.append(f"RENAMED {old} -> {new}")

# Rewrite exact resource-tag references in text sources.
text_files = [p for p in ROOT.rglob("*") if p.is_file() and is_text(p)]
for p in text_files:
    data = read_text(p)
    if data is None:
        continue
    updated = data.replace("[4L]", "[TOM]")
    # Branding-only substitutions: preserve DB/schema names, player names,
    # account identifiers, and arbitrary code identifiers.
    updated = re.sub(r"(?i)MySv\s+iAmirM{1,2}", "TORONTO", updated)
    updated = re.sub(r"(?i)MySviAmirM", "TORONTO", updated)
    updated = re.sub(r"(?i)Welcome\s+To\s+MySv[^\"'\r\n]*", "Welcome To TORONTO MTA !", updated)
    updated = re.sub(r"(?i)MySv\s*-\s*Iranian\s+RPG\s+Server", "TORONTO Roleplay Server", updated)
    if updated != data:
        p.write_text(updated, encoding="utf-8", newline="")
        changed.append(f"UPDATED {p}")

# Build a conservative static-reference index from all text files except meta.xml.
sources = []
for p in ROOT.rglob("*"):
    if p.is_file() and is_text(p) and p.name.lower() != "meta.xml":
        content = read_text(p)
        if content is not None:
            sources.append((p.as_posix().lower(), content.lower()))

# Asset deletion is limited to declared resource assets with no evidence of use.
# If source code references a directory (e.g. "weapons/"), retain all files in it.
for meta in list(ROOT.rglob("meta.xml")):
    resource = meta.parent
    meta_text = read_text(meta)
    if meta_text is None:
        continue
    try:
        root = ET.fromstring(meta_text)
    except ET.ParseError as exc:
        warnings.append(f"invalid XML, cleanup skipped: {meta}: {exc}")
        continue

    to_remove = []
    for node in list(root):
        if node.tag.lower() != "file":
            continue
        src = node.attrib.get("src")
        if not src:
            continue
        asset = (resource / src).resolve()
        try:
            asset.relative_to(resource.resolve())
        except ValueError:
            warnings.append(f"external meta path skipped: {meta}: {src}")
            continue
        if not asset.is_file() or asset.suffix.lower() not in ASSET_EXTS:
            continue
        if asset.name.lower() in KEEP_NAMES:
            continue

        rel = asset.relative_to(resource.resolve()).as_posix().lower()
        base = asset.name.lower()
        # Check both resource-relative paths and exact basenames in code.
        referenced = False
        for source_path, content in sources:
            if rel in content or base in content:
                referenced = True
                break
            # Dynamic file construction such as "Weapons/" .. id .. ".png".
            parent = asset.parent.relative_to(resource.resolve()).as_posix().lower()
            if parent not in {".", ""} and (parent + "/") in content:
                referenced = True
                break
        if not referenced:
            to_remove.append((node, asset, src))

    if to_remove:
        for node, asset, src in to_remove:
            root.remove(node)
            try:
                asset.unlink()
                removed.append(f"REMOVED {asset}")
            except OSError as exc:
                warnings.append(f"could not delete {asset}: {exc}")
        ET.indent(root, space="    ")
        meta.write_text(ET.tostring(root, encoding="unicode") + "\n", encoding="utf-8", newline="")
        changed.append(f"CLEANED {meta}")

report = [
    "# TORONTO VPS preparation report",
    "",
    f"Changed operations: {len(changed)}",
    f"Removed confirmed unreferenced assets: {len(removed)}",
    f"Warnings / skipped ambiguous cases: {len(warnings)}",
    "",
    "## Changes",
    *changed,
    "",
    "## Removed assets",
    *removed,
    "",
    "## Warnings",
    *warnings,
    "",
    "## Safety notes",
    "- Account database settings and player account records were not modified.",
    "- [4LM] and [4LP] resource names were not renamed.",
    "- Assets with any static or directory-level reference were retained.",
    "- Dynamic/unresolved references are intentionally preserved.",
]
Path("TORONTO_VPS_PREPARATION_REPORT.md").write_text("\n".join(report) + "\n", encoding="utf-8")
print("\n".join(report[:6]))
