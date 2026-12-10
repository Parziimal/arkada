#!/usr/bin/env python3
"""GHSL GHS-BUILT-H (ANBH, 2018) → şehir başına küçük bina yüksekliği ızgarası.

DECISIONS D54. GitHub Actions'ta çalışır (.github/workflows/building-heights.yml):
JRC sunucusuna geliştirme ortamından erişilemiyor, Actions makinelerinden
erişiliyor.

Kaynak: JRC Global Human Settlement Layer, GHS-BUILT-H R2023A, ANBH (Average
Net Building Height = hücredeki binaların ortalama yüksekliği, metre), 2018.
Lisans CC BY 4.0, © Avrupa Birliği, 1995-2023.

Çıktı (assets/heights/):
  <şehir>.bin  'AGH1' biçimi (lib/core/map_style/height_grid.dart okur):
      4 bayt  'AGH1'
      1 bayt  sürüm (1), 3 bayt boş
      4 × f64 batı, kuzey, hücre boylam (derece), hücre enlem (derece)
      2 × u32 sütun, satır
      kalan   zlib(uint8[satır × sütun]), kuzeyden güneye satır satır;
              değer = metre (yuvarlanmış, 255'te kesilmiş), 0 = bina yok / veri yok
  index.json  şehirler, sınırları, kaynak ve atıf

Kullanım:  python scripts/data/build_height_grids.py --out assets/heights
"""
from __future__ import annotations

import argparse
import datetime as dt
import html.parser
import json
import math
import os
import re
import struct
import sys
import time
import urllib.request
import zlib

import numpy as np
import rasterio
from rasterio.transform import from_origin
from rasterio.warp import Resampling, reproject, transform_bounds

BASE = "https://jeodpp.jrc.ec.europa.eu/ftp/jrc-opendata/GHSL/GHS_BUILT_H_GLOBE_R2023A/"
# Yedek kaynak: DLR World Settlement Footprint 3D (90 m, ortalama bina
# yüksekliği, CC BY 4.0). JRC'ye ulaşılamazsa kullanılır.
DLR = "https://download.geoservice.dlr.de/WSF3D/files/"
UA = "Arkada-data/1.0 (+https://github.com/Parziimal)"

# Hücre: 3 açı saniyesi (≈ 90 m × 70 m İstanbul'da).
CELL = 1.0 / 1200.0

# (batı, güney, doğu, kuzey). Büyük şehirlerin yoğun yapılaşmış kısmı.
CITIES: dict[str, tuple[float, float, float, float]] = {
    "istanbul": (28.50, 40.80, 29.45, 41.25),
    "ankara": (32.55, 39.75, 33.05, 40.05),
    "izmir": (26.95, 38.30, 27.30, 38.55),
    "bursa": (28.85, 40.15, 29.20, 40.28),
    "antalya": (30.55, 36.83, 30.85, 36.97),
}

# Kontrol noktaları (günlüğe yazılır): (ad, boylam, enlem)
PROBES = [
    ("İstanbul Levent", 29.0110, 41.0790),
    ("İstanbul Maslak", 29.0200, 41.1090),
    ("İstanbul Ataşehir finans", 29.1250, 40.9920),
    ("İstanbul Mecidiyeköy", 28.9960, 41.0670),
    ("İstanbul Kadıköy Moda", 29.0270, 40.9820),
    ("İstanbul Fatih Sultanahmet", 28.9770, 41.0060),
    ("Ankara Kızılay", 32.8540, 39.9200),
    ("İzmir Alsancak", 27.1430, 38.4360),
]


class _Links(html.parser.HTMLParser):
    def __init__(self) -> None:
        super().__init__()
        self.links: list[str] = []

    def handle_starttag(self, tag, attrs):
        if tag == "a":
            for k, v in attrs:
                if k == "href" and v and not v.startswith(("?", "/", "http")):
                    self.links.append(v)


def fetch(url: str, tries: int = 3) -> bytes:
    """JRC sunucusu zaman zaman çok yavaş: uzun zaman aşımı + yeniden deneme."""
    last: Exception | None = None
    for i in range(tries):
        t0 = time.time()
        try:
            req = urllib.request.Request(url, headers={"User-Agent": UA})
            with urllib.request.urlopen(req, timeout=90) as r:
                data = r.read()
            log(f"  GET {url} → {len(data)} bayt, {time.time() - t0:.1f} sn")
            return data
        except Exception as e:  # zaman aşımı, bağlantı kopması, 5xx
            last = e
            log(f"  GET {url} denemesi {i + 1}/{tries} başarısız ({time.time() - t0:.0f} sn): {e}")
            time.sleep(10 * (i + 1))
    raise RuntimeError(f"{url} indirilemedi: {last}")


def listing(url: str) -> list[str]:
    p = _Links()
    p.feed(fetch(url).decode("utf-8", "replace"))
    out = []
    for name in p.links:
        if name not in out and name not in ("../",):
            out.append(name)
    return out


def log(*a) -> None:
    print(*a, flush=True)


def find_product() -> tuple[str, str]:
    """ANBH ürün klasörü: önce WGS84 3ss, yoksa Mollweide 100 m."""
    names = listing(BASE)
    log("GHS_BUILT_H_GLOBE_R2023A:", names)
    for pattern, kind in (("ANBH.*4326_3ss", "4326"), ("ANBH.*54009_100", "54009")):
        for n in names:
            if re.search(pattern, n):
                return BASE + n.rstrip("/") + "/", kind
    raise SystemExit("ANBH ürünü bulunamadı")


def vsi(url_zip: str, inner: str | None = None) -> str:
    """Uzak zip içindeki GeoTIFF'e GDAL yolu (yalnız gereken baytlar okunur)."""
    if inner is None:
        inner = os.path.basename(url_zip).replace(".zip", ".tif")
    return f"/vsizip//vsicurl/{url_zip}/{inner}"


def tile_sources(product: str) -> tuple[list[str], str | None]:
    """V1-0 altındaki karo zip'leri ve (varsa) tüm dünya zip'i."""
    v = product + "V1-0/"
    names = listing(v)
    log("V1-0:", names)
    whole = next((v + n for n in names if n.endswith(".zip")), None)
    tiles: list[str] = []
    if "tiles/" in names:
        tnames = listing(v + "tiles/")
        tiles = [v + "tiles/" + n for n in tnames if n.endswith(".zip")]
        log(f"tiles/: {len(tiles)} zip, ör. {[os.path.basename(t) for t in tiles[:5]]}")
    return tiles, whole


def dlr_sources() -> tuple[dict[str, list[str]], str]:
    """WSF3D yükseklik dosyaları: bir VRT varsa o (GDAL gereken pencereyi
    okur), yoksa adlarındaki boylam/enlemden şehri kapsayan GeoTIFF'ler."""
    names = listing(DLR)
    log("WSF3D files/:", names[:40], f"(toplam {len(names)})")
    dirs = [n for n in names if n.endswith("/") and re.search("height", n, re.I)]
    files = [DLR + n for n in names if not n.endswith("/")]
    for d in dirs:
        sub = listing(DLR + d)
        log(f"WSF3D {d}:", sub[:40], f"(toplam {len(sub)})")
        files += [DLR + d + n for n in sub if not n.endswith("/")]
    hfiles = [f for f in files if re.search("height", os.path.basename(f), re.I)]
    vrt = [f for f in hfiles if f.endswith(".vrt")]
    if vrt:
        log("WSF3D VRT:", vrt[0])
        return {c: [f"/vsicurl/{vrt[0]}"] for c in CITIES}, "WSF3D"
    tifs = [f for f in hfiles if f.endswith((".tif", ".tiff"))]
    log(f"WSF3D yükseklik GeoTIFF: {len(tifs)}, ör. {[os.path.basename(t) for t in tifs[:5]]}")
    if len(tifs) == 1:
        return {c: [f"/vsicurl/{tifs[0]}"] for c in CITIES}, "WSF3D"
    out: dict[str, list[str]] = {c: [] for c in CITIES}
    for t in tifs:
        # Adda geçen iki işaretli sayı: (boylam, enlem) köşe ya da (enlem, boylam).
        nums = [int(x) for x in re.findall(r"[-+]?\d+", os.path.basename(t))]
        for city, (w, so, e, n) in CITIES.items():
            for i in range(len(nums) - 1):
                a, b = nums[i], nums[i + 1]
                if (w - 2 <= a <= e + 1 and so - 2 <= b <= n + 1) or (so - 2 <= a <= n + 1 and w - 2 <= b <= e + 1):
                    if f"/vsicurl/{t}" not in out[city]:
                        out[city].append(f"/vsicurl/{t}")
    for city, srcs in out.items():
        log(f"WSF3D {city}: {[os.path.basename(x) for x in srcs]}")
    return out, "WSF3D"


RC = re.compile(r"_R(\d+)_C(\d+)\.zip$")


def pick_tiles(tiles: list[str]) -> dict[str, list[str]]:
    """Şehir başına gereken karolar. Bir karonun sınırından karo boyunu çıkarıp
    satır/sütunu hesaplar, sonra seçilenlerin sınırlarını doğrular."""
    by_rc = {}
    for t in tiles:
        m = RC.search(t)
        if m:
            by_rc[(int(m.group(1)), int(m.group(2)))] = t
    if not by_rc:
        return {}
    # Ortalara yakın bir karo: sınırları ve boyutu.
    (r0, c0), t0 = sorted(by_rc.items())[len(by_rc) // 2]
    with rasterio.open(vsi(t0)) as ds:
        b = ds.bounds
        crs = ds.crs
        log(f"örnek karo R{r0}_C{c0}: {b} crs={crs} boyut={ds.width}x{ds.height} "
            f"tür={ds.dtypes[0]} nodata={ds.nodata}")
    w = b.right - b.left
    h = b.top - b.bottom
    out: dict[str, list[str]] = {}
    for city, bbox in CITIES.items():
        x0, y0, x1, y1 = transform_bounds("EPSG:4326", crs, *bbox, densify_pts=21)
        cols = range(c0 + math.floor((x0 - b.left) / w), c0 + math.floor((x1 - b.left) / w) + 1)
        rows = range(r0 + math.floor((b.top - y1) / h), r0 + math.floor((b.top - y0) / h) + 1)
        sel = [by_rc[(r, c)] for r in rows for c in cols if (r, c) in by_rc]
        log(f"{city}: karolar {[os.path.basename(s) for s in sel]}")
        out[city] = sel
    return out


def grid_for(city: str, sources: list[str]) -> np.ndarray:
    west, south, east, north = CITIES[city]
    cols = round((east - west) / CELL)
    rows = round((north - south) / CELL)
    dst = np.zeros((rows, cols), dtype=np.float32)
    dst_t = from_origin(west, north, CELL, CELL)
    for src_path in sources:
        with rasterio.open(src_path) as ds:
            # Yalnız şehri kapsayan pencere okunur.
            sx0, sy0, sx1, sy1 = transform_bounds("EPSG:4326", ds.crs, west, south, east, north, densify_pts=21)
            win = rasterio.windows.from_bounds(sx0, sy0, sx1, sy1, ds.transform)
            win = win.intersection(rasterio.windows.Window(0, 0, ds.width, ds.height))
            win = win.round_offsets().round_lengths()
            if win.width <= 0 or win.height <= 0:
                continue
            data = ds.read(1, window=win, masked=True).astype(np.float32).filled(0)
            part = np.zeros_like(dst)
            reproject(
                source=data,
                destination=part,
                src_transform=ds.window_transform(win),
                src_crs=ds.crs,
                src_nodata=0,
                dst_transform=dst_t,
                dst_crs="EPSG:4326",
                dst_nodata=0,
                resampling=Resampling.average if "54009" in src_path else Resampling.bilinear,
            )
            dst = np.maximum(dst, part)
    return dst


def write_grid(path: str, city: str, h: np.ndarray) -> dict:
    west, south, east, north = CITIES[city]
    q = np.clip(np.rint(h), 0, 255).astype(np.uint8)
    rows, cols = q.shape
    head = b"AGH1" + struct.pack("<BBBB", 1, 0, 0, 0)
    head += struct.pack("<dddd", west, north, CELL, CELL)
    head += struct.pack("<II", cols, rows)
    body = zlib.compress(q.tobytes(), 9)
    with open(path, "wb") as f:
        f.write(head + body)
    nz = q[q > 0]
    stats = {
        "cells": int(q.size),
        "builtCells": int(nz.size),
        "p50": int(np.percentile(nz, 50)) if nz.size else 0,
        "p90": int(np.percentile(nz, 90)) if nz.size else 0,
        "p99": int(np.percentile(nz, 99)) if nz.size else 0,
        "max": int(nz.max()) if nz.size else 0,
        "bytes": len(head) + len(body),
    }
    log(f"{city}: {cols}x{rows} hücre, {stats}")
    return stats


def probe(grids: dict[str, np.ndarray]) -> None:
    for name, lon, lat in PROBES:
        for city, (w, s, e, n) in CITIES.items():
            if w <= lon < e and s <= lat < n and city in grids:
                g = grids[city]
                r = int((n - lat) / CELL)
                c = int((lon - w) / CELL)
                win = g[max(r - 2, 0):r + 3, max(c - 2, 0):c + 3]
                log(f"kontrol {name}: {g[r, c]:.1f} m (5×5 en çok {win.max():.1f}, ort {win.mean():.1f})")


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default="assets/heights")
    ap.add_argument("--source", choices=["auto", "ghsl", "dlr"], default="auto")
    args = ap.parse_args()
    os.environ.setdefault("GDAL_HTTP_USERAGENT", UA)
    os.environ.setdefault("CPL_VSIL_CURL_ALLOWED_EXTENSIONS", ".zip,.tif")
    os.environ.setdefault("GDAL_DISABLE_READDIR_ON_OPEN", "EMPTY_DIR")
    os.environ.setdefault("GDAL_HTTP_TIMEOUT", "180")
    os.environ.setdefault("GDAL_HTTP_MAX_RETRY", "5")
    os.environ.setdefault("GDAL_HTTP_RETRY_DELAY", "10")
    os.makedirs(args.out, exist_ok=True)

    per_city: dict[str, list[str]] = {}
    whole = None
    source_name = ""
    attribution = ""
    if args.source in ("auto", "ghsl"):
        try:
            product, kind = find_product()
            log("ürün:", product, kind)
            tiles, whole = tile_sources(product)
            per_city = {c: [vsi(t) for t in ts] for c, ts in (pick_tiles(tiles) if tiles else {}).items()}
            if whole and not any(per_city.values()):
                per_city = {c: [vsi(whole)] for c in CITIES}
            source_name = os.path.basename(product.rstrip("/"))
            attribution = "GHS-BUILT-H R2023A © European Union, 1995-2023 (JRC), CC BY 4.0"
        except Exception as e:
            log(f"GHSL kullanılamadı: {e}")
            per_city = {}
    if not any(per_city.values()) and args.source in ("auto", "dlr"):
        per_city, source_name = dlr_sources()
        attribution = "WSF 3D © DLR (German Aerospace Center), CC BY 4.0"
    grids: dict[str, np.ndarray] = {}
    index = {
        "format": "AGH1",
        "source": source_name,
        "attribution": attribution,
        "generated": dt.date.today().isoformat(),
        "cities": {},
    }
    for city in CITIES:
        sources = per_city.get(city, [])
        if not sources:
            log(f"{city}: kaynak yok, atlanıyor")
            continue
        g = grid_for(city, sources)
        grids[city] = g
        stats = write_grid(os.path.join(args.out, f"{city}.bin"), city, g)
        w, s, e, n = CITIES[city]
        index["cities"][city] = {"bbox": [w, s, e, n], "file": f"{city}.bin", **stats}
    probe(grids)
    with open(os.path.join(args.out, "index.json"), "w", encoding="utf-8") as f:
        json.dump(index, f, ensure_ascii=False, indent=2)
        f.write("\n")
    if not index["cities"]:
        sys.exit("hiç ızgara üretilemedi")


if __name__ == "__main__":
    main()
