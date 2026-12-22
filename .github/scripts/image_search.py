"""Download openly licensed reference images into RefImages/<search>/."""
import json
import os
import re
import sys
import time
import urllib.error
import urllib.parse
import urllib.request

MAX_LIMIT = 30
MAX_BYTES = 8 * 1024 * 1024
AGENT = "MdlTrace-ImageSearch/1.0 (https://github.com/rtischeduler/MdlTrace)"


def fetch(url, cap=MAX_BYTES):
    req = urllib.request.Request(url, headers={"User-Agent": AGENT})
    for attempt in range(3):
        try:
            with urllib.request.urlopen(req, timeout=30) as res:
                data = res.read(cap + 1)
            break
        except urllib.error.HTTPError as err:
            if err.code != 429 or attempt == 2:
                raise
            time.sleep(10 * (attempt + 1))
    if len(data) > cap:
        raise ValueError("file too large")
    return data


def api(base, **params):
    return json.loads(fetch(base + "?" + urllib.parse.urlencode(params)))


def commons(query):
    data = api("https://commons.wikimedia.org/w/api.php",
               action="query", format="json", generator="search",
               gsrsearch=query + " filetype:bitmap", gsrnamespace=6, gsrlimit=50,
               prop="imageinfo", iiprop="url|extmetadata", iiurlwidth=1280)
    pages = data.get("query", {}).get("pages", {}).values()
    for page in sorted(pages, key=lambda p: p.get("index", 0)):
        info = page["imageinfo"][0]
        meta = info.get("extmetadata", {})
        yield {
            "url": info.get("thumburl") or info["url"],
            "page": info["descriptionurl"],
            "author": re.sub(r"<[^>]+>", "", meta.get("Artist", {}).get("value", "")),
            "license": meta.get("LicenseShortName", {}).get("value", ""),
        }


def openverse(query):
    # Anonymous requests are limited to 20 results per page.
    data = api("https://api.openverse.org/v1/images/", q=query, page_size=20)
    for item in data.get("results", []):
        yield {
            "url": item["url"],
            "page": item.get("foreign_landing_url") or item["url"],
            "author": item.get("creator") or "",
            "license": f"{item.get('license', '')} {item.get('license_version') or ''}".strip(),
        }


# Platform names match logos and unrelated pages, so they never count on their own.
PLATFORMS = {"roblox", "minecraft", "fortnite"}
# Filler words are searched for, but a result does not have to mention them.
GENERIC = PLATFORMS | {"game", "the", "of", "a", "in", "and", "new", "update", "trying",
                       "picture", "pictures", "image", "images"}


def relevant(query, results):
    """Drop logos and off-topic results, then put the closest matches first."""
    words = [w.rstrip("s") or w for w in re.findall(r"\w+", query.lower())]
    specific = [w for w in words if w not in GENERIC] or words
    unwanted = [w for w in ("logo", "icon") if w not in words]
    needed = len(specific) if len(specific) <= 2 else -(-2 * len(specific) // 3)
    scored = []
    for item in results:
        title = item.get("title", "").lower()
        text = f"{title} {item.get('url', '')} {item.get('image', '')}".lower()
        if any(re.search(rf"\b{w}s?\b", title) for w in unwanted):
            continue
        if min(int(item.get("width") or 999), int(item.get("height") or 999)) < 250:
            continue
        if sum(w in text for w in specific) >= needed:
            scored.append((sum(w in text for w in words), item))
    scored.sort(key=lambda pair: -pair[0])  # stable: keeps search rank on ties
    return [item for _, item in scored]


def duckduckgo(query):
    """Web-wide image search, no key needed (unofficial, via the ddgs library)."""
    from ddgs import DDGS

    # One wording can come back full of logos, so pool a few variations.
    found, errors = {}, []
    # Also search without the platform name, which tends to swamp the results.
    plain = " ".join(w for w in query.split() if w.lower() not in PLATFORMS) or query
    for wording in (query, plain, f"{query} gameplay", f"{plain} screenshot", f"{plain} wiki"):
        for attempt in range(2):
            try:
                for item in DDGS().images(wording, max_results=100):
                    found.setdefault(item["image"], item)
                break
            except Exception as err:
                errors.append(err)
                time.sleep(5)
        time.sleep(2)
    if not found and errors:
        raise errors[-1]
    matches = relevant(query, found.values())
    print(f"::notice::{len(matches)} of {len(found)} web results matched your words")
    if errors:
        print(f"::warning::{len(errors)} search requests failed, last: {errors[-1]}")
    if found and not matches:
        titles = " | ".join(i.get("title", "")[:40] for i in list(found.values())[:10])
        print(f"::warning::The search engine returned: {titles}")
        print("::warning::No web result matched your words.")
        return
    for item in matches:
        yield {
            "url": item["image"],
            "key": item["image"],
            "page": item.get("url") or item["image"],
            "author": item.get("source") or "",
            "license": "license unknown",
        }


def youtube(query):
    """Video thumbnails from YouTube's own search, no key needed (via yt-dlp)."""
    import yt_dlp

    # A long sentence finds very few videos, so also try it without filler words.
    words = query.lower().split()
    core = [w for w in words if w in PLATFORMS or w not in GENERIC]
    plain = [w for w in core if w not in PLATFORMS]
    wordings = dict.fromkeys(" ".join(w) for w in (words, core, plain) if w)

    found = {}
    with yt_dlp.YoutubeDL({"extract_flat": True, "quiet": True}) as ydl:
        for wording in wordings:
            results = ydl.extract_info(f"ytsearch{MAX_LIMIT}:{wording}", download=False)
            for video in results["entries"]:
                found.setdefault(video["id"], video)
    print(f"::notice::YouTube found {len(found)} videos")
    videos = found.values()
    for video in videos:
        page = f"https://www.youtube.com/watch?v={video['id']}"
        base = f"https://i.ytimg.com/vi/{video['id']}/"
        yield {
            "url": base + "maxresdefault.jpg",
            "fallback": base + "hqdefault.jpg",  # not every video has the large one
            "page": page,
            "author": video.get("channel") or "YouTube",
            "license": "license unknown",
        }


def extension(data):
    if data.startswith(b"\xff\xd8\xff"):
        return "jpg"
    if data.startswith(b"\x89PNG"):
        return "png"
    if data[:4] == b"RIFF" and data[8:12] == b"WEBP":
        return "webp"
    return None


def web(query):
    """Web search first; if it fails, alternate between Openverse and Commons."""
    try:
        yield from duckduckgo(query)
        return  # backups are only for when the search itself fails
    except Exception as err:
        print(f"::warning::Web search failed, using backup sources: {err}")
    lists = []
    for source in (openverse, commons):
        try:
            lists.append(list(source(query)))
        except Exception as err:
            print(f"::warning::{source.__name__} search failed: {err}")
    for i in range(max(map(len, lists), default=0)):
        for results in lists:
            if i < len(results):
                yield results[i]


def candidates(query):
    """Web results, plus YouTube thumbnails (every other pick) when ticked."""
    include = os.environ.get("YOUTUBE", "true") == "true"
    videos = []
    if include:
        try:
            videos = list(youtube(query))
        except Exception as err:
            print(f"::warning::YouTube search failed: {err}")
    others = web(query)
    if not include:
        others = (i for i in others
                  if not re.search(r"ytimg\.com|youtube\.com|youtu\.be", i["url"] + i["page"]))
    for video in videos:
        yield video
        if (item := next(others, None)) is not None:
            yield item
    yield from others


def main():
    query = " ".join(os.environ.get("QUERY", "").split())
    folder_name = re.sub(r"[^\w \-]", "", query).strip()[:60]
    if not folder_name:
        sys.exit("Enter a search with at least one letter or number.")
    try:
        limit = int(os.environ.get("LIMIT") or 10)
    except ValueError:
        sys.exit("Limit must be a whole number.")
    limit = max(1, min(limit, MAX_LIMIT))

    folder = os.path.join("RefImages", folder_name)
    os.makedirs(folder, exist_ok=True)
    credits = os.path.join(folder, "SOURCES.md")
    old = ""
    if os.path.exists(credits):
        with open(credits, encoding="utf-8") as f:
            old = f.read()

    number = max((int(m.group(1)) for n in os.listdir(folder)
                  if (m := re.match(r"(\d+)\.", n))), default=0)
    lines = []
    for item in candidates(query):
        if len(lines) >= limit:
            break
        key = item.get("key", item["page"])
        if f"<{key}>" in old or any(f"<{key}>" in l for l in lines):
            continue
        try:
            time.sleep(1)  # stay within the image hosts' rate limits
            try:
                data = fetch(item["url"])
            except urllib.error.HTTPError:
                if "fallback" not in item:
                    raise
                data = fetch(item["fallback"])
            ext = extension(data)
            if not ext:
                continue
        except Exception as err:
            print(f"::warning::Skipped {item['url']}: {err}")
            continue
        number += 1
        name = f"{number:03d}.{ext}"
        with open(os.path.join(folder, name), "wb") as f:
            f.write(data)
        author = " ".join(item["author"].split()) or "unknown"
        lines.append(f"- {name}: {author}, {item['license'] or 'see source'}, <{item['page']}>"
                     + (f", image <{key}>" if key != item["page"] else "") + "\n")

    if not lines:
        if not os.listdir(folder):
            os.rmdir(folder)
        print("::error::No new images saved. See the warnings on this run.")
        sys.exit("No new images found. Try simpler or different words.")

    with open(credits, "a", encoding="utf-8") as f:
        if not old:
            f.write(f"# {query}\n\n")
        f.writelines(lines)

    message = f"Saved {len(lines)} of {limit} requested images to {folder}"
    print(f"::notice::{message}")
    if summary := os.environ.get("GITHUB_STEP_SUMMARY"):
        with open(summary, "a", encoding="utf-8") as f:
            f.write(message + "\n")


if __name__ == "__main__":
    main()
