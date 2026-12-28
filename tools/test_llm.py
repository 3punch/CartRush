import json, sys, time, urllib.request

PORT = int(sys.argv[1]) if len(sys.argv) > 1 else 11435
URL = f"http://127.0.0.1:{PORT}/api/chat"
MODEL = "qwen3.5:4b"

SCHEMA = {
    "type": "object",
    "properties": {
        "products": {
            "type": "array",
            "minItems": 6,
            "maxItems": 6,
            "items": {
                "type": "object",
                "properties": {
                    "for": {"type": "string", "enum": ["player", "rival"]},
                    "request": {"type": "string"},
                    "name": {"type": "string"},
                    "brand": {"type": "string"},
                    "category": {"type": "string", "enum": ["sneaker", "bottle", "can", "bag", "box", "jar", "fruit", "bar", "tube"]},
                    "color": {"type": "string"},
                    "price": {"type": "number"},
                    "volume_l": {"type": "number"},
                    "slogan": {"type": "string"},
                },
                "required": ["for", "request", "name", "brand", "category", "color", "price", "volume_l", "slogan"],
            },
        }
    },
    "required": ["products"],
}

SYSTEM = (
    "You are the product designer for CART RUSH, a supermarket game where two players race to fill a shopping cart. "
    "Given product requests from two players, invent exactly 6 products (3 for 'player', 3 for 'rival', same order as the requests). "
    "Rules: realistic retail price in USD; volume_l = realistic shelf/cart volume in liters INCLUDING packaging (e.g. soda can 0.33, sneaker box 4.5, watermelon 6, perfume 0.1, headphones box 1.2); "
    "category = the closest package shape; color = hex like #ff5a1f; brand = short invented brand name; name = catchy product name; slogan = max 6 words, funny. "
    "Make the value density (price per liter) vary between products. Reply with JSON only."
)

USER = "Player requests: running shoes, energy drink, watermelon. Rival requests: milk chocolate bar, perfume, wireless headphones."


def run(think, label):
    body = {
        "model": MODEL,
        "stream": False,
        "think": think,
        "keep_alive": "10m",
        "messages": [
            {"role": "system", "content": SYSTEM},
            {"role": "user", "content": USER},
        ],
        "format": SCHEMA,
        "options": {"temperature": 0.8, "num_predict": 1400},
    }
    data = json.dumps(body).encode()
    req = urllib.request.Request(URL, data=data, headers={"Content-Type": "application/json"})
    opener = urllib.request.build_opener(urllib.request.ProxyHandler({}))
    t0 = time.time()
    with opener.open(req, timeout=300) as r:
        resp = json.loads(r.read().decode())
    dt = time.time() - t0
    msg = resp.get("message", {})
    content = msg.get("content", "")
    print(f"===== {label} | total {dt:.1f}s | load {resp.get('load_duration', 0)/1e9:.1f}s | prompt {resp.get('prompt_eval_count')} tok | out {resp.get('eval_count')} tok | {resp.get('eval_count', 0)/max(resp.get('eval_duration', 1)/1e9, 1e-9):.1f} tok/s")
    thinking = msg.get("thinking", "")
    if thinking:
        print("THINKING:", thinking[:300].replace("\n", " "), "...")
    try:
        parsed = json.loads(content)
        for p in parsed["products"]:
            print(f"  [{p['for']:6}] {p['request']:22} -> {p['name']} / {p['brand']} | {p['category']:8} {p['color']} | ${p['price']} | {p['volume_l']}L | ${p['price']/max(p['volume_l'],0.01):.1f}/L | {p['slogan']}")
    except Exception as e:
        print("JSON PARSE FAIL:", e)
        print(content[:1200])


if __name__ == "__main__":
    run(False, "think=false (cold start)")
    run(False, "think=false (warm)")
