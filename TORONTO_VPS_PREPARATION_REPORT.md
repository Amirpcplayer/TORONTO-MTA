# TORONTO VPS preparation report

Changed operations: 0
Removed confirmed unreferenced assets: 4
Warnings / skipped ambiguous cases: 1
Validation findings: 4

## Restored assets

## Changes

## Removed assets
REMOVED MiniMap/SEGOEUI.ttf
REMOVED MiniMap/map.png
REMOVED MiniMap/px.png
REMOVED Report/Image.png

## Warnings
invalid XML, cleanup skipped: [TOM]Hd/files/hdro/meta.xml: junk after document element: line 54, column 0

## Validation findings
MISSING META SOURCE [TOM]Accounts/meta.xml: html/images/cj_1.png
MISSING META SOURCE [TOM]Accounts/meta.xml: html/images/cj_2.png
MISSING HTML/CSS ASSET [TOM]Accounts/html/login.html: images/cj_1.png
MISSING HTML/CSS ASSET [TOM]Accounts/html/login.html: images/cj_2.png

## Safety notes
- Account database settings, player account records, and historical nickname logs were not modified.
- [4LM] and [4LP] resource names were not renamed.
- References are normalized for both slash styles, including dynamic directory references.
- Dynamic/unresolved references are intentionally preserved.
