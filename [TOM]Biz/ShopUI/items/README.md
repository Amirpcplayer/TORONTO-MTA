# Shop item images

Add the PNG files in this folder using these exact names:

- 1.png — IR-MCI SIM card
- 2.png — MTN Irancell SIM card
- 4.png — Fandak
- 5.png — Cigar
- 6.png — Ab Madani
- 7.png — Cake
- 8.png — Kerm
- 9.png — Golden fishing rod
- 10.png — Iron fishing rod
- 12.png — Token
- 14.png — Gasoline (shared by 10L, 30L, 60L and 90L)
- Camera.png — Camera

The UI has a built-in fallback when an image is missing.
The Biz resource already registers these image paths in `meta.xml`. Add all of the PNGs before starting/restarting `[TOM]Biz` so MTA can load them. For the inventory panel, copy the matching images to `[TOM]Inventory/Items/` using the ID filenames listed in that folder's `SHOP-ITEMS-README.md`.
