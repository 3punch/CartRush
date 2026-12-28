import json, os, sys, urllib.request

ROOT = r"C:/Users/goatt/WorkBuddy AI/2026-12-28-16-48-37/project/assets"
API = "https://api.polyhaven.com"
UA = {"User-Agent": "Mozilla/5.0 cartrush-asset-fetch"}


def get_json(url):
    req = urllib.request.Request(url, headers=UA)
    with urllib.request.urlopen(req, timeout=30) as r:
        return json.loads(r.read().decode())


def download(url, path):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    if os.path.exists(path) and os.path.getsize(path) > 0:
        return os.path.getsize(path)
    req = urllib.request.Request(url, headers=UA)
    with urllib.request.urlopen(req, timeout=180) as r, open(path, "wb") as f:
        while True:
            chunk = r.read(1 << 16)
            if not chunk:
                break
            f.write(chunk)
    return os.path.getsize(path)


def fetch_texture(asset, outname):
    files = get_json(f"{API}/files/{asset}")
    dst = os.path.join(ROOT, "textures", outname)
    total = 0
    for key, out in [("Diffuse", "diffuse.jpg"), ("nor_gl", "normal.jpg"), ("arm", "arm.jpg")]:
        node = files[key]["1k"]
        fmt = "jpg" if "jpg" in node else "png"
        url = node[fmt]["url"]
        size = download(url, os.path.join(dst, out))
        total += size
        print(f"  {outname}/{out}: {size / 1e6:.2f} MB", flush=True)
    return total


def fetch_hdri(asset, outname):
    files = get_json(f"{API}/files/{asset}")
    url = files["hdri"]["1k"]["hdr"]["url"]
    dst = os.path.join(ROOT, "hdri", outname + ".hdr")
    size = download(url, dst)
    print(f"  hdri {outname}: {size / 1e6:.2f} MB", flush=True)
    return size


def fetch_model(asset):
    files = get_json(f"{API}/files/{asset}")
    node = files["gltf"]["1k"]["gltf"]
    dst_dir = os.path.join(ROOT, "models", asset)
    total = download(node["url"], os.path.join(dst_dir, asset + ".gltf"))
    for rel, info in node.get("include", {}).items():
        total += download(info["url"], os.path.join(dst_dir, rel))
    print(f"  model {asset}: {total / 1e6:.2f} MB", flush=True)
    return total


if __name__ == "__main__":
    grand = 0
    for a, o in [("interior_tiles", "floor"), ("white_plaster_02", "wall"), ("wood_table_001", "wood"), ("ceiling_interior", "ceiling")]:
        print("texture", a, flush=True)
        try:
            grand += fetch_texture(a, o)
        except Exception as e:
            print("  FAILED texture", a, e, flush=True)
    print("hdri", flush=True)
    try:
        grand += fetch_hdri("empty_warehouse_01", "store")
    except Exception as e:
        print("  FAILED hdri", e, flush=True)
    models = ["bananas", "food_apple_01", "food_pears_asian_01", "food_pomegranate_01", "food_lime_01", "food_kiwi_01",
              "food_avocado_01", "lemon", "croissant", "hamburger_buns", "carrot_cake", "strawberry_chocolate_cake",
              "sweet_potato", "yellow_onion", "long_life_food", "russian_food_cans_01"]
    for m in models:
        print("model", m, flush=True)
        try:
            grand += fetch_model(m)
        except Exception as e:
            print("  FAILED model", m, e, flush=True)
    print(f"TOTAL {grand / 1e6:.1f} MB", flush=True)
