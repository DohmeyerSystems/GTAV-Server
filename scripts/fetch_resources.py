#!/usr/bin/env python3
"""
Führt ein txAdmin-Recipe (YAML) aus und vendort das Ergebnis ins Repo.

Unterstützte Actions: download_github, download_file, unzip, move_path,
copy_path, remove_path, waste_time, connect_database, query_database.

Datenbank-Actions werden NICHT ausgeführt. Stattdessen werden die
SQL-Dateien in Ausführungsreihenfolge nach ./sql/ kopiert und später mit
scripts/setup-db.sh eingespielt.

Ablauf:
  1. Recipe wird in einem leeren Staging-Ordner ausgeführt.
  2. Jede Resource-Kategorie aus staging/resources/[...] ersetzt die
     gleichnamige Kategorie in server-data/resources/ (eigene Kategorien
     wie [custom] oder [maps] werden nie angefasst).
  3. Die Upstream-Configs (server.cfg, ox.cfg, ...) landen in
     recipe/upstream/ zum Vergleichen – die eigenen Configs in
     server-data/ werden NICHT überschrieben.
  4. Dateien aus overrides/ ersetzen die gleichnamigen Upstream-Dateien
     (eigene Config-Anpassungen überleben so jedes Update).
  5. recipe/resources.lock.json hält fest, welche Version jeder
     Download hatte (Commit-SHA bzw. Release-Tag).

Aufruf:  python3 scripts/fetch_resources.py [recipe/qbox-stable.yaml]
"""

import json
import re
import shutil
import subprocess
import sys
import tempfile
import time
import urllib.request
import zipfile
from datetime import datetime, timezone
from pathlib import Path

import yaml

REPO = Path(__file__).resolve().parent.parent
SERVER_DATA = REPO / "server-data"
SQL_DIR = REPO / "sql"
UPSTREAM_DIR = REPO / "recipe" / "upstream"
LOCK_FILE = REPO / "recipe" / "resources.lock.json"
OVERRIDES_DIR = REPO / "overrides"

lock = {"generated": None, "recipe": None, "github": {}, "files": {}}
sql_files = []


def log(msg):
    print(f"[fetch] {msg}", flush=True)


def resolve(base, rel):
    p = (base / rel).resolve()
    if base.resolve() not in p.parents and p != base.resolve():
        raise RuntimeError(f"Pfad verlässt das Staging-Verzeichnis: {rel}")
    return p


def run(cmd, cwd=None):
    subprocess.run(cmd, cwd=cwd, check=True, stdout=subprocess.DEVNULL)


def download_github(base, task):
    src = task["src"].rstrip("/")
    ref = task.get("ref", "HEAD")
    dest = resolve(base, task["dest"])
    with tempfile.TemporaryDirectory() as tmp:
        run(["git", "init", "-q", tmp])
        run(["git", "-C", tmp, "remote", "add", "origin", src])
        run(["git", "-C", tmp, "fetch", "-q", "--depth", "1", "origin", ref])
        run(["git", "-C", tmp, "checkout", "-q", "FETCH_HEAD"])
        sha = subprocess.check_output(
            ["git", "-C", tmp, "rev-parse", "HEAD"], text=True).strip()
        source = Path(tmp) / task["subpath"] if task.get("subpath") else Path(tmp)
        shutil.rmtree(Path(tmp) / ".git", ignore_errors=True)
        dest.parent.mkdir(parents=True, exist_ok=True)
        if dest.exists():
            shutil.rmtree(dest)
        shutil.copytree(source, dest)
    lock["github"][task["dest"]] = {"src": src, "ref": ref, "commit": sha}
    log(f"git  {src}@{ref} -> {task['dest']} ({sha[:8]})")


class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, *args, **kwargs):
        return None


def release_tag(url):
    """Ermittelt bei .../releases/latest/download/... den echten Tag."""
    m = re.search(r"/releases/download/([^/]+)/", url)
    if m:
        return m.group(1)
    if "/releases/latest/download/" not in url:
        return None
    opener = urllib.request.build_opener(NoRedirect)
    try:
        opener.open(urllib.request.Request(url, method="HEAD"))
    except urllib.error.HTTPError as e:
        loc = e.headers.get("Location", "")
        m = re.search(r"/releases/download/([^/]+)/", loc)
        if m:
            return m.group(1)
    return None


def raw_via_git(url, path):
    """Fallback für raw.githubusercontent.com-URLs: Datei per git holen."""
    m = re.match(r"https://raw\.githubusercontent\.com/([^/]+)/([^/]+)/([^/]+)/(.+)", url)
    if not m:
        return False
    owner, repo, ref, file = m.groups()
    with tempfile.TemporaryDirectory() as tmp:
        run(["git", "init", "-q", tmp])
        run(["git", "-C", tmp, "remote", "add", "origin", f"https://github.com/{owner}/{repo}"])
        run(["git", "-C", tmp, "fetch", "-q", "--depth", "1", "origin", ref])
        run(["git", "-C", tmp, "checkout", "-q", "FETCH_HEAD", "--", file])
        shutil.copy2(Path(tmp) / file, path)
    return True


def download_file(base, task):
    url = task["url"]
    path = resolve(base, task["path"])
    path.parent.mkdir(parents=True, exist_ok=True)
    if url.startswith("https://raw.githubusercontent.com/"):
        try:
            if raw_via_git(url, path):
                lock["files"][task["path"]] = {"url": url, "tag": None}
                log(f"file {url} (via git)")
                return
        except subprocess.CalledProcessError:
            pass  # normaler HTTP-Download unten
    for attempt in range(4):
        try:
            with urllib.request.urlopen(url, timeout=120) as r, open(path, "wb") as f:
                shutil.copyfileobj(r, f)
            break
        except Exception as e:  # Netzwerkfehler -> Retry mit Backoff
            if attempt == 3:
                raise
            log(f"Fehler bei {url}: {e} – neuer Versuch")
            time.sleep(2 ** (attempt + 1))
    tag = release_tag(url)
    lock["files"][task["path"]] = {"url": url, "tag": tag}
    log(f"file {url} ({tag or '-'})")


def unzip(base, task):
    src = resolve(base, task["src"])
    dest = resolve(base, task["dest"])
    dest.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(src) as z:
        for member in z.namelist():
            resolve(dest, member)  # Zip-Slip-Schutz
        z.extractall(dest)


def move_or_copy(base, task, move):
    src = resolve(base, task["src"])
    dest = resolve(base, task["dest"])
    if dest.exists():
        if not task.get("overwrite", False):
            raise RuntimeError(f"Ziel existiert: {task['dest']}")
        shutil.rmtree(dest) if dest.is_dir() else dest.unlink()
    dest.parent.mkdir(parents=True, exist_ok=True)
    if move:
        shutil.move(src, dest)
    elif src.is_dir():
        shutil.copytree(src, dest)
    else:
        shutil.copy2(src, dest)


def remove_path(base, task):
    p = resolve(base, task["path"])
    if p.is_dir():
        shutil.rmtree(p)
    elif p.exists():
        p.unlink()


def query_database(base, task):
    src = resolve(base, task["file"])
    sql_files.append((task["file"], src.read_text(encoding="utf-8")))


def apply_overrides(res_out):
    """overrides/<pfad> ersetzt server-data/resources/<pfad> (z. B. Configs)."""
    if not OVERRIDES_DIR.exists():
        return
    for src in sorted(OVERRIDES_DIR.rglob("*")):
        if not src.is_file() or src.name == "README.md":
            continue
        rel = src.relative_to(OVERRIDES_DIR)
        dest = res_out / rel
        if not dest.parent.exists():
            log(f"WARNUNG: Override ohne Ziel-Resource: overrides/{rel}")
            continue
        shutil.copy2(src, dest)
        log(f"Override: {rel}")


def main():
    recipe_path = Path(sys.argv[1] if len(sys.argv) > 1 else REPO / "recipe" / "qbox-stable.yaml")
    recipe = yaml.safe_load(recipe_path.read_text(encoding="utf-8"))
    lock["recipe"] = str(recipe_path.relative_to(REPO))
    lock["generated"] = datetime.now(timezone.utc).isoformat(timespec="seconds")

    handlers = {
        "download_github": download_github,
        "download_file": download_file,
        "unzip": unzip,
        "move_path": lambda b, t: move_or_copy(b, t, move=True),
        "copy_path": lambda b, t: move_or_copy(b, t, move=False),
        "remove_path": remove_path,
        "waste_time": lambda b, t: time.sleep(int(t.get("seconds", 1))),
        "connect_database": lambda b, t: None,
        "query_database": query_database,
    }

    with tempfile.TemporaryDirectory() as staging_dir:
        staging = Path(staging_dir)
        for task in recipe["tasks"]:
            action = task["action"]
            if action not in handlers:
                raise RuntimeError(f"Unbekannte Action: {action}")
            handlers[action](staging, task)

        # Resources übernehmen (nur Kategorien, die das Recipe liefert)
        res_out = SERVER_DATA / "resources"
        res_out.mkdir(parents=True, exist_ok=True)
        # .gitignore-Dateien der Resources entfernen, sonst würden z. B.
        # gebaute Web-UIs (web/, dist/) nicht mit eingecheckt
        for gi in (staging / "resources").rglob(".gitignore"):
            gi.unlink()
        for category in sorted((staging / "resources").iterdir()):
            target = res_out / category.name
            if target.exists():
                shutil.rmtree(target)
            shutil.copytree(category, target)
            log(f"Kategorie aktualisiert: resources/{category.name}")

        # Eigene Anpassungen an Upstream-Dateien wieder drüberlegen
        apply_overrides(res_out)

        # Eigenes Logo für den Loadscreen übernehmen
        logo = SERVER_DATA / "myLogo.png"
        logo_target = res_out / "[standalone]" / "loadscreen" / "html" / "assets" / "logo.png"
        if logo.exists() and logo_target.parent.exists():
            shutil.copy2(logo, logo_target)

        # Upstream-Configs zum Vergleich ablegen
        if UPSTREAM_DIR.exists():
            shutil.rmtree(UPSTREAM_DIR)
        UPSTREAM_DIR.mkdir(parents=True)
        for f in staging.iterdir():
            if f.is_file():
                shutil.copy2(f, UPSTREAM_DIR / f.name)

    # SQL in Reihenfolge ablegen
    if SQL_DIR.exists():
        for old in SQL_DIR.glob("[0-9][0-9]_*.sql"):
            old.unlink()
    SQL_DIR.mkdir(exist_ok=True)
    for i, (origin, content) in enumerate(sql_files, start=1):
        name = re.sub(r"[^A-Za-z0-9_.-]+", "_", origin.strip("./").replace("/", "__"))
        name = re.sub(r"_+", "_", name).strip("_")
        (SQL_DIR / f"{i:02d}_{name}").write_text(
            f"-- Quelle: {origin}\n{content}", encoding="utf-8")
    log(f"{len(sql_files)} SQL-Dateien nach sql/ geschrieben")

    LOCK_FILE.write_text(json.dumps(lock, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    log(f"Lockfile: {LOCK_FILE.relative_to(REPO)}")


if __name__ == "__main__":
    main()
