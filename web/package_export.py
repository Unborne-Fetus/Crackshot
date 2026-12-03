"""Stamp one Godot export with content-addressed browser asset names."""
import argparse
import gzip
import hashlib
import json
from pathlib import Path
import re


def package(source: Path, target: Path, compress_wasm: bool) -> None:
    assets = {
        p.name: p.read_bytes()
        for p in sorted(source.glob("index.*"))
        if p.is_file() and p.suffix not in {".html", ".import"}
    }
    required = {"index.js", "index.wasm", "index.pck"}
    if not required.issubset(assets) or any(not assets[name] for name in required):
        raise ValueError("Godot export is missing its JS, WASM, or game pack")
    digest = hashlib.sha256()
    for name, data in assets.items():
        digest.update(name.encode() + b"\0" + hashlib.sha256(data).digest())
    stem = "index." + digest.hexdigest()[:20]

    def stamped(name: str) -> str:
        return stem + name[len("index"):]

    page = (source / "index.html").read_text(encoding="utf-8")
    engine = re.search(r"const engine = new Engine\((\{[^\n]*\})\);", page)
    if not engine:
        raise ValueError("Could not find the generated Godot engine config")
    config = json.loads(engine[1])
    if config.get("executable") != "index":
        raise ValueError("Expected the Godot export executable to be index")
    config["executable"] = stem
    config["fileSizes"] = {stamped(name): len(assets[name]) for name in ("index.pck", "index.wasm")}
    page = page[:engine.start(1)] + json.dumps(config, separators=(",", ":")) + page[engine.end(1):]
    for name in assets:
        page = page.replace('"' + name + '"', '"' + stamped(name) + '"')

    if compress_wasm:
        # Keep the same Godot URL contract and stream-decompress the packed WASM.
        fetch = """
  const fetchAsset = window.fetch.bind(window);
  window.fetch = async (resource, options) => {
    const url = new URL(typeof resource === "string" || resource instanceof URL ? resource : resource.url, document.baseURI);
    if (url.href !== new URL(WASM_NAME, document.baseURI).href) return fetchAsset(resource, options);
    url.pathname += ".bin";
    const packed = await fetchAsset(url, options);
    if (!packed.ok) throw new Error("WebAssembly download failed: " + packed.status);
    return new Response(packed.body.pipeThrough(new DecompressionStream("gzip")), {
      headers: {"Content-Type": "application/wasm", "Content-Length": WASM_SIZE}
    });
  };
""".replace("WASM_NAME", json.dumps(stamped("index.wasm"))).replace("WASM_SIZE", json.dumps(str(len(assets["index.wasm"]))))
        page = page.replace("  const engine = new Engine(", fetch + "  const engine = new Engine(", 1)

    # Require a separate empty output directory so no legacy paths can leak in.
    target.mkdir(parents=True, exist_ok=True)
    if any(target.iterdir()):
        raise ValueError("Packaging requires an empty output directory")
    for name, data in assets.items():
        new_name = stamped(name)
        if compress_wasm and name == "index.wasm":
            new_name += ".bin"
            data = gzip.compress(data, compresslevel=6, mtime=0)
        (target / new_name).write_bytes(data)
    (target / "index.html").write_text(page, encoding="utf-8")
    print(stem)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("--compress-wasm", action="store_true")
    args = parser.parse_args()
    package(args.source, args.output, args.compress_wasm)
