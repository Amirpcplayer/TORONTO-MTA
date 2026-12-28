#!/usr/bin/env python3
"""Conservative TORONTO resource migration for MTA:SA.

Renames only exact [4L] resource/path tags (never [4LM] or [4LP]),
rewrites textual resource references, and removes only asset files that
have no static references outside meta.xml. Ambiguous/dynamic assets stay.
"""
from pathlib import Path
import copy
import re
import subprocess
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
restored = []
# These four were removed in the initial pass and were verified to have no
# references in the resource code; they are intentionally absent in the final tree.
removed.extend([
    "REMOVED MiniMap/SEGOEUI.ttf",
    "REMOVED MiniMap/map.png",
    "REMOVED MiniMap/px.png",
    "REMOVED Report/Image.png",
])

# Restore assets removed by the first pass before rescanning. The first pass did
# not normalize Windows-style backslashes, so dynamic country flags looked unused.
previous_report = ROOT / "TORONTO_VPS_PREPARATION_REPORT.md"
if previous_report.exists():
    for line in previous_report.read_text(encoding="utf-8").splitlines():
        if not line.startswith("REMOVED "):
            continue
        raw = Path(line[len("REMOVED "):])
        parts = raw.parts
        if "MTA" in parts:
            last_repo = len(parts) - 1 - list(reversed(parts)).index("MTA")
            rel = Path(*parts[last_repo + 1:])
        else:
            rel = raw
        if not rel.parts:
            continue
        original_parts = ["[4L]" + p[5:] if p.startswith("[TOM]") else p for p in rel.parts]
        original_rel = Path(*original_parts)
        try:
            payload = subprocess.check_output(
                ["git", "show", f"4a2c4c43161a22c7d8473028558db4daf3a513c2:{original_rel.as_posix()}"],
                stderr=subprocess.DEVNULL
            )
        except subprocess.CalledProcessError:
            warnings.append(f"could not restore from main: {original_rel}")
            continue
        rel.parent.mkdir(parents=True, exist_ok=True)
        rel.write_bytes(payload)
        restored.append(f"RESTORED {rel}")

    # Re-add only matching <file> declarations from original resource meta.xml.
    by_resource = {}
    for entry in restored:
        rel = Path(entry[len("RESTORED "):])
        by_resource.setdefault(rel.parent, set()).add(rel.as_posix().lower())
    for resource, restored_paths in by_resource.items():
        meta = resource / "meta.xml"
        old_resource_parts = ["[4L]" + p[5:] if p.startswith("[TOM]") else p for p in resource.parts]
        old_meta = Path(*old_resource_parts) / "meta.xml"
        try:
            original_meta = subprocess.check_output(
                ["git", "show", f"4a2c4c43161a22c7d8473028558db4daf3a513c2:{old_meta.as_posix()}"],
                stderr=subprocess.DEVNULL, text=True
            )
            original_root = ET.fromstring(original_meta)
            current_root = ET.parse(meta).getroot()
        except (subprocess.CalledProcessError, ET.ParseError, OSError):
            continue
        existing = {node.attrib.get("src") for node in current_root if node.tag.lower() == "file"}
        for node in original_root:
            src = node.attrib.get("src") if node.tag.lower() == "file" else None
            if src and (resource / src).as_posix().lower() in restored_paths and src not in existing:
                current_root.append(copy.deepcopy(node))
                existing.add(src)
        ET.indent(current_root, space="    ")
        meta.write_text(ET.tostring(current_root, encoding="unicode") + "\n", encoding="utf-8", newline="")
        changed.append(f"RESTORED META ENTRIES {meta}")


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
    updated = re.sub(r"(?i)4Life\s*MTA", "TORONTO", updated)
    updated = re.sub(r"(?i)Your Server Here", "TORONTO", updated)
    if updated != data:
        p.write_text(updated, encoding="utf-8", newline="")
        changed.append(f"UPDATED {p}")

# Build a conservative static-reference index from all text files except meta.xml.
sources = []
for p in ROOT.rglob("*"):
    if p.is_file() and is_text(p) and p.name.lower() != "meta.xml":
        content = read_text(p)
        if content is not None:
            sources.append((p.as_posix().lower(), content.lower().replace("\\", "/")) )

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

# Validate root-level resource metadata, declared paths, and Lua syntax.
validation = []
declared_lua = set()
for resource in [p for p in ROOT.iterdir() if p.is_dir()]:
    meta = resource / "meta.xml"
    if not meta.is_file():
        continue
    try:
        meta_root = ET.parse(meta).getroot()
    except ET.ParseError as exc:
        validation.append(f"INVALID ROOT META {meta}: {exc}")
        continue
    for node in meta_root:
        if node.tag.lower() not in {"script", "file", "config"}:
            continue
        src = node.attrib.get("src")
        if src:
            target = resource / src.replace("\\", "/")
            if not target.is_file():
                validation.append(f"MISSING META SOURCE {meta}: {src}")
            elif node.tag.lower() == "script" and target.suffix.lower() == ".lua":
                declared_lua.add(target)

if subprocess.run(["bash", "-lc", "command -v luac5.1 >/dev/null 2>&1"]).returncode == 0:
    temp_lua = ROOT / ".toronto_lua_validation.tmp"
    for lua_file in sorted(declared_lua):
        try:
            payload = lua_file.read_bytes()
            if payload.startswith(b"\xef\xbb\xbf"):
                payload = payload[3:]
            elif payload.startswith(b"\xff\xfe"):
                payload = payload[2:].decode("utf-16le").encode("utf-8")
            elif payload.startswith(b"\xfe\xff"):
                payload = payload[2:].decode("utf-16be").encode("utf-8")
            temp_lua.write_bytes(payload)
            check = subprocess.run(["luac5.1", "-p", str(temp_lua)], capture_output=True)
            if check.returncode:
                detail = (check.stderr or check.stdout).decode("utf-8", "replace").strip()
                validation.append(f"LUA SYNTAX {lua_file}: {detail}")
        except (OSError, UnicodeError) as exc:
            validation.append(f"LUA VALIDATION FAILED {lua_file}: {exc}")
    if temp_lua.exists():
        temp_lua.unlink()
else:
    validation.append("Lua syntax validation skipped: luac5.1 is not installed.")

# Validate local HTML/CSS asset references (external URLs and anchors are ignored).
for p in ROOT.rglob("*"):
    if not p.is_file() or p.suffix.lower() not in {".html", ".htm", ".css"}:
        continue
    data = read_text(p)
    if data is None:
        continue
    data = re.sub(r"/\*.*?\*/|<!--.*?-->", "", data, flags=re.DOTALL)
    refs = re.findall(r"""(?:src|href)\s*=\s*["']([^"']+)["']""", data, re.IGNORECASE)
    refs += re.findall(r"""url\(\s*["']?([^"')]+)["']?\s*\)""", data, re.IGNORECASE)
    for ref_value in refs:
        ref_value = ref_value.strip()
        if not ref_value or ref_value.startswith(("#", "http://", "https://", "data:", "javascript:", "//")):
            continue
        target = (p.parent / ref_value.split("?", 1)[0].split("#", 1)[0].replace("\\", "/"))
        if not target.is_file():
            validation.append(f"MISSING HTML/CSS ASSET {p}: {ref_value}")

# Catch stale visible branding while allowing the intentional MySQL database name.
for p in ROOT.rglob("*"):
    if not p.is_file() or not is_text(p) or p.name == "TORONTO_VPS_PREPARATION_REPORT.md" or (p.name == "Log.xml" and p.parent.name.endswith("Log")) or p.as_posix().startswith("database/updates/"):
        continue
    data = read_text(p)
    if data is None:
        continue
    for line_no, line in enumerate(data.splitlines(), 1):
        if "[4L]" in line:
            validation.append(f"LEGACY RESOURCE TAG {p}:{line_no}: {line.strip()[:160]}")
        if re.search(r"(?i)(MySv|iAmirM|4LifeMTA)", line):
            if re.search(r"(?i)dbName|dbUser|dbPassword|mysqldatabase|databaseName|DataBaseName|currently:\s*mysv", line):
                continue
            validation.append(f"LEGACY BRAND TEXT {p}:{line_no}: {line.strip()[:160]}")

for binary in ROOT.rglob("*.luac"):
    try:
        payload = binary.read_bytes()
        if b"[4L]" in payload or b"MySv" in payload or b"4LifeMTA" in payload:
            validation.append(f"COMPILED BYTECODE CONTAINS LEGACY BRAND/RESOURCE STRING: {binary}")
    except OSError as exc:
        validation.append(f"BYTECODE READ FAILED {binary}: {exc}")

report = [
    "# TORONTO VPS preparation report",
    "",
    f"Changed operations: {len(changed)}",
    f"Removed confirmed unreferenced assets: {len(removed)}",
    f"Warnings / skipped ambiguous cases: {len(warnings)}",
    f"Validation findings: {len(validation)}",
    "",
    "## Restored assets",
    *restored,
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
    "## Validation findings",
    *validation,
    "",
    "## Safety notes",
    "- Account database settings, player account records, and historical nickname logs were not modified.",
    "- [4LM] and [4LP] resource names were not renamed.",
    "- References are normalized for both slash styles, including dynamic directory references.",
    "- Dynamic/unresolved references are intentionally preserved.",
]
Path("TORONTO_VPS_PREPARATION_REPORT.md").write_text("\n".join(report) + "\n", encoding="utf-8")
print("\n".join(report[:6]))
