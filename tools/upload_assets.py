import hashlib, json, os, pathlib, subprocess, time

API = "https://apis.roblox.com/assets/v1/"
TYPES = {
    ".mp3": ("Audio", "audio/mpeg"), ".ogg": ("Audio", "audio/ogg"), ".wav": ("Audio", "audio/wav"),
    ".flac": ("Audio", "audio/flac"), ".png": ("Decal", "image/png"), ".jpg": ("Decal", "image/jpeg"),
    ".tga": ("Decal", "image/tga"), ".bmp": ("Decal", "image/bmp"), ".fbx": ("Model", "model/fbx"),
}
ROOT = pathlib.Path("Assets")
MANIFEST = ROOT / "manifest.json"
OUTPUT = pathlib.Path("EditedScripts/ReplicatedStorage/Source/AssetIds.lua")


def curl(*args):
    key = os.environ["ROBLOX_API_KEY"]
    done = subprocess.run(["curl", "-sS", "--fail-with-body", "-H", f"x-api-key: {key}", *args], capture_output=True, text=True)
    if done.returncode:
        raise SystemExit(f"Roblox API error: {done.stdout or done.stderr}")
    return json.loads(done.stdout)


def upload(path, kind, mime, creator):
    request = {"assetType": kind, "displayName": path.stem[:50], "description": "Null-Script asset",
               "creationContext": {"creator": creator}}
    operation = curl("-X", "POST", API + "assets", "-F", "request=" + json.dumps(request),
                     "-F", f'fileContent=@"{path}";type={mime}')
    for _ in range(60):
        if operation.get("done"):
            break
        time.sleep(3)
        operation = curl(API + operation["path"])
    asset = operation.get("response", {}).get("assetId")
    if not asset:
        raise SystemExit(f"{path}: no asset id returned: {operation}")
    return int(asset)


def lua_table(manifest):
    rows = [f'\t[{json.dumps(key)}] = {entry["id"]},' for key, entry in sorted(manifest.items())]
    return "return {\n" + "".join(row + "\n" for row in rows) + "}\n"


def main():
    dry = os.environ.get("DRY_RUN") == "true"
    manifest = json.loads(MANIFEST.read_text()) if MANIFEST.exists() else {}
    for path in sorted(ROOT.rglob("*")):
        if path.suffix.lower() not in TYPES:
            continue
        key = path.relative_to(ROOT).with_suffix("").as_posix()
        digest = hashlib.sha256(path.read_bytes()).hexdigest()
        if manifest.get(key, {}).get("sha256") == digest:
            continue
        print(("Would upload " if dry else "Uploading ") + str(path))
        if dry:
            continue
        kind, mime = TYPES[path.suffix.lower()]
        field = "groupId" if os.environ["CREATOR_TYPE"] == "group" else "userId"
        manifest[key] = {"id": upload(path, kind, mime, {field: os.environ["CREATOR_ID"]}), "sha256": digest}
        MANIFEST.write_text(json.dumps(manifest, indent=1) + "\n")
    if manifest and not dry:
        OUTPUT.parent.mkdir(parents=True, exist_ok=True)
        OUTPUT.write_text(lua_table(manifest))


if __name__ == "__main__":
    main()
