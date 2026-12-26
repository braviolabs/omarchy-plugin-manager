#!/usr/bin/env python3
"""Arch, Omarchy, and AUR package backend for the macOS Tahoe App Store.

Read-only inventory, search, package metadata, and update checks.
Uses pacman, checkupdates, vercmp, and the public AUR RPC v5 API.
Never runs pacman -Sy or executes untrusted command strings.
"""
import argparse
import concurrent.futures
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import time
import urllib.error
import urllib.parse
import urllib.request

AUR_RPC_BASE = "https://aur.archlinux.org/rpc/v5"
USER_AGENT = "OmarchyAppStore/1.0"
CACHE_DIR = Path(os.environ.get("XDG_CACHE_HOME") or (Path.home() / ".cache")) / "omarchy"
UPDATES_CACHE = CACHE_DIR / "app-store-pkg-updates.json"
UPDATES_TTL = 900  # 15 minutes
PKG_NAME_RE = re.compile(r"^[a-z0-9@._+-]+$")

# Curated shelves for the Packages Discover tab so the page feels rich and
# immediately useful like the Mac App Store before typing a search query.
CURATED_SHELVES = [
    {
        "id": "essentials",
        "title": "Essential Tools",
        "subtitle": "Fast, modern utilities for everyday Linux workflows",
        "packages": [
            {"name": "ripgrep", "source": "repo", "category": "CLI", "tagline": "Ultra-fast recursive search tool", "accent": "#0a84ff", "icon": "󰍉"},
            {"name": "fd", "source": "repo", "category": "CLI", "tagline": "Simple, fast alternative to find", "accent": "#5e5ce6", "icon": "󰈞"},
            {"name": "bat", "source": "repo", "category": "CLI", "tagline": "A cat clone with syntax highlighting", "accent": "#bf5af2", "icon": "󰈙"},
            {"name": "btop", "source": "repo", "category": "System", "tagline": "Resource monitor for CPU, RAM & disk", "accent": "#ff375f", "icon": "󰄪"},
            {"name": "eza", "source": "repo", "category": "CLI", "tagline": "Modern, colorful replacement for ls", "accent": "#30d158", "icon": "󰉋"},
            {"name": "fzf", "source": "repo", "category": "CLI", "tagline": "Command-line fuzzy finder", "accent": "#ff9f0a", "icon": "󰱼"},
            {"name": "zoxide", "source": "repo", "category": "CLI", "tagline": "Smarter cd command for your terminal", "accent": "#64d2ff", "icon": "󰑓"},
            {"name": "jq", "source": "repo", "category": "Developer", "tagline": "Lightweight JSON processor", "accent": "#ffd60a", "icon": "󰘦"},
            {"name": "fastfetch", "source": "repo", "category": "System", "tagline": "Fast system information fetcher", "accent": "#32ade6", "icon": "󰌢"},
        ],
    },
    {
        "id": "creative",
        "title": "Create & Media",
        "subtitle": "Graphics, video, audio, and productivity apps",
        "packages": [
            {"name": "gimp", "source": "repo", "category": "Graphics", "tagline": "GNU Image Manipulation Program", "accent": "#ff9f0a", "icon": "󰏘"},
            {"name": "inkscape", "source": "repo", "category": "Design", "tagline": "Professional vector graphics editor", "accent": "#5e5ce6", "icon": "󰕙"},
            {"name": "blender", "source": "repo", "category": "3D", "tagline": "3D creation suite and renderer", "accent": "#ff6b22", "icon": "󰂫"},
            {"name": "obs-studio", "source": "repo", "category": "Video", "tagline": "Streaming and screen recording", "accent": "#64d2ff", "icon": "󰕧"},
            {"name": "vlc", "source": "repo", "category": "Media", "tagline": "Universal multimedia player", "accent": "#ff9500", "icon": "󰕼"},
            {"name": "mpv", "source": "repo", "category": "Media", "tagline": "Minimalist high-performance video player", "accent": "#bf5af2", "icon": "󰐊"},
            {"name": "kdenlive", "source": "repo", "category": "Video", "tagline": "Non-linear video editor", "accent": "#0a84ff", "icon": "󰿎"},
            {"name": "audacity", "source": "repo", "category": "Audio", "tagline": "Multi-track audio recorder & editor", "accent": "#ff375f", "icon": "󰋋"},
            {"name": "libreoffice-fresh", "source": "repo", "category": "Office", "tagline": "Complete open-source office suite", "accent": "#30d158", "icon": "󰈙"},
        ],
    },
    {
        "id": "developer",
        "title": "Developer Tools",
        "subtitle": "Editors, containers, runtimes, and Git workflows",
        "packages": [
            {"name": "neovim", "source": "repo", "category": "Editor", "tagline": "Hyperextensible Vim-based editor", "accent": "#30d158", "icon": "󰕷"},
            {"name": "lazygit", "source": "repo", "category": "Git", "tagline": "Simple terminal UI for Git commands", "accent": "#ff453a", "icon": "󰊢"},
            {"name": "docker", "source": "repo", "category": "Containers", "tagline": "Pack, ship and run apps in containers", "accent": "#0a84ff", "icon": "󰡨"},
            {"name": "github-cli", "source": "repo", "category": "Git", "tagline": "Official GitHub command-line tool", "accent": "#8e8e93", "icon": "󰊤"},
            {"name": "tmux", "source": "repo", "category": "Terminal", "tagline": "Terminal multiplexer for power users", "accent": "#30d158", "icon": "󰆍"},
            {"name": "zed", "source": "repo", "category": "Editor", "tagline": "High-performance multiplayer code editor", "accent": "#5e5ce6", "icon": "󰨞"},
            {"name": "rust", "source": "repo", "category": "Language", "tagline": "Systems programming language toolchain", "accent": "#ff6b22", "icon": "󱘗"},
            {"name": "go", "source": "repo", "category": "Language", "tagline": "Core compiler tools for Go", "accent": "#64d2ff", "icon": "󰟓"},
            {"name": "httpie", "source": "repo", "category": "Network", "tagline": "Modern user-friendly HTTP client", "accent": "#32ade6", "icon": "󰖟"},
        ],
    },
]

POPULAR_AUR_NAMES = [
    "yay",
    "visual-studio-code-bin",
    "brave-bin",
    "spotify",
    "google-chrome",
    "1password",
    "slack-desktop",
    "zoom",
    "obsidian-bin",
    "localsend-bin",
    "zen-browser-bin",
    "cursor-bin",
    "postman-bin",
    "vesktop-bin",
    "notion-app-electron",
    "ttf-ms-fonts",
    "downgrade",
    "paru-bin",
]

ACCENT_PALETTE = [
    "#0a84ff", "#5e5ce6", "#bf5af2", "#ff375f",
    "#ff9f0a", "#30d158", "#64d2ff", "#32ade6",
]


def accent_for_name(name: str) -> str:
    h = 0
    for ch in name:
        h = (h * 31 + ord(ch)) & 0xFFFFFFFF
    return ACCENT_PALETTE[h % len(ACCENT_PALETTE)]


def initials_for_name(name: str) -> str:
    parts = [p for p in re.split(r"[-_.\s]+", name) if p]
    if len(parts) >= 2:
        return (parts[0][0] + parts[1][0]).upper()
    return name[:2].upper() if name else "PK"


def run_cmd(args, timeout=20, accepted=(0,)):
    result = subprocess.run(
        args,
        capture_output=True,
        text=True,
        timeout=timeout,
        env={**os.environ, "LC_ALL": "C"},
    )
    if result.returncode not in accepted:
        err = (result.stderr or result.stdout or "").strip()
        raise RuntimeError(err or f"{args[0]} exited {result.returncode}")
    return result.stdout


def installed_map():
    """Return {pkg_name: version} for all installed packages."""
    out = run_cmd(["pacman", "-Q"], accepted=(0, 1))
    result = {}
    for line in out.splitlines():
        parts = line.split(maxsplit=1)
        if len(parts) == 2:
            result[parts[0]] = parts[1]
    return result


def foreign_map():
    """Return {pkg_name: version} for foreign (AUR/local) packages."""
    out = run_cmd(["pacman", "-Qm"], accepted=(0, 1))
    result = {}
    for line in out.splitlines():
        parts = line.split(maxsplit=1)
        if len(parts) == 2:
            result[parts[0]] = parts[1]
    return result


def fetch_aur_json(path_and_query: str, timeout=12):
    url = f"{AUR_RPC_BASE}{path_and_query}"
    req = urllib.request.Request(url, headers={"User-Agent": USER_AGENT})
    with urllib.request.urlopen(req, timeout=timeout) as resp:
        data = json.loads(resp.read(4 * 1024 * 1024))
    if not isinstance(data, dict) or data.get("type") == "error":
        raise RuntimeError(data.get("error", "AUR RPC error") if isinstance(data, dict) else "Invalid AUR response")
    return data.get("results") or []


def parse_pacman_info_blocks(text: str):
    """Parse `pacman -Qi` or `pacman -Si` output into list of dicts."""
    items = []
    for block in text.strip().split("\n\n"):
        if not block.strip():
            continue
        fields = {}
        key = None
        for line in block.splitlines():
            m = re.match(r"^(\S[^:]*?)\s+:\s?(.*)$", line)
            if m:
                key = m.group(1).strip()
                fields[key] = m.group(2).strip()
            elif line[:1].isspace() and key:
                fields[key] += " " + line.strip()
        if fields.get("Name"):
            items.append(fields)
    return items


def parse_list_field(value: str):
    if not value or value == "None":
        return []
    return [tok for tok in value.split() if tok and tok != "None"]


def package_safety_sets(packages):
    """Compute bundled & critical protection sets (inspired by mateus.omaplug)."""
    omarchy = Path(os.environ.get("OMARCHY_PATH") or "/usr/share/omarchy")
    bundled = {"base", "omarchy", "omarchy-settings", "omarchy-keyring"}
    base_list = omarchy / "install/omarchy-base.packages"
    if base_list.is_file():
        for line in base_list.read_text(errors="replace").splitlines():
            name = line.split("#", 1)[0].strip()
            if name:
                bundled.add(name)

    critical = {
        "base", "omarchy", "omarchy-dev", "omarchy-settings", "pacman", "sudo", "systemd",
        "linux", "linux-lts", "linux-zen", "linux-hardened", "linux-firmware", "linux-aurora",
        "mkinitcpio", "limine", "grub", "efibootmgr", "networkmanager", "iwd", "cryptsetup",
        "lvm2", "btrfs-progs", "e2fsprogs", "xfsprogs", "hyprland", "quickshell", "python",
        "glibc", "bash", "coreutils", "yay", "aura", "omarchy-mac-boot",
    }
    for path in Path("/usr/lib/modules").glob("*/pkgbase"):
        try:
            critical.add(path.read_text(errors="replace").strip())
        except OSError:
            pass

    providers = {}
    by_name = {}
    for item in packages:
        by_name[item["name"]] = item
        for p in [item["name"]] + item.get("provides", []):
            bare = re.split(r"[<>=]", p)[0]
            providers.setdefault(bare, set()).add(item["name"])

    expanded_critical = set()
    pending = list(critical)
    while pending:
        cur = pending.pop()
        if cur in expanded_critical:
            continue
        expanded_critical.add(cur)
        for prov in providers.get(cur, ()):
            if prov not in expanded_critical:
                pending.append(prov)
        pkg = by_name.get(cur)
        if pkg:
            for dep in pkg.get("depends", []):
                bare = re.split(r"[<>=:]", dep)[0]
                if bare and bare not in expanded_critical:
                    pending.append(bare)

    return bundled, expanded_critical


def cmd_featured():
    inst = installed_map()
    # Batch query repo versions for curated packages so cards show live versions
    all_names = [p["name"] for shelf in CURATED_SHELVES for p in shelf["packages"]]
    repo_meta = {}
    try:
        out = run_cmd(["pacman", "-Si", "--"] + all_names, accepted=(0, 1))
        for f in parse_pacman_info_blocks(out):
            repo_meta[f["Name"]] = {
                "version": f.get("Version", ""),
                "repo": f.get("Repository", "extra"),
                "description": f.get("Description", ""),
                "size": f.get("Installed Size", ""),
            }
    except Exception:
        pass

    shelves = []
    for shelf in CURATED_SHELVES:
        pkgs = []
        for p in shelf["packages"]:
            name = p["name"]
            meta = repo_meta.get(name, {})
            is_inst = name in inst
            pkgs.append({
                "name": name,
                "version": inst.get(name) or meta.get("version", ""),
                "repo": meta.get("repo", "extra"),
                "source": "repo",
                "category": p["category"],
                "description": p["tagline"] or meta.get("description", ""),
                "fullDescription": meta.get("description", p["tagline"]),
                "size": meta.get("size", ""),
                "installed": is_inst,
                "installedVersion": inst.get(name, ""),
                "accent": p["accent"],
                "icon": p["icon"],
                "initials": initials_for_name(name),
            })
        shelves.append({
            "id": shelf["id"],
            "title": shelf["title"],
            "subtitle": shelf["subtitle"],
            "packages": pkgs,
        })

    # Fetch popular AUR packages live via AUR RPC v5
    aur_items = []
    aur_error = ""
    try:
        query = "?" + urllib.parse.urlencode([("arg[]", n) for n in POPULAR_AUR_NAMES])
        results = fetch_aur_json("/info" + query, timeout=10)
        results.sort(key=lambda r: float(r.get("Popularity") or 0), reverse=True)
        for r in results:
            name = str(r.get("Name") or "")
            if not name:
                continue
            aur_items.append({
                "name": name,
                "version": str(r.get("Version") or ""),
                "repo": "aur",
                "source": "aur",
                "category": "AUR",
                "description": str(r.get("Description") or "AUR package"),
                "installed": name in inst,
                "installedVersion": inst.get(name, ""),
                "votes": int(r.get("NumVotes") or 0),
                "popularity": round(float(r.get("Popularity") or 0), 2),
                "maintainer": str(r.get("Maintainer") or "Orphaned"),
                "url": str(r.get("URL") or ""),
                "outOfDate": bool(r.get("OutOfDate")),
                "accent": accent_for_name(name),
                "initials": initials_for_name(name),
            })
    except Exception as exc:
        aur_error = str(exc)

    return {
        "ok": True,
        "installedCount": len(inst),
        "shelves": shelves,
        "aurPopular": aur_items,
        "aurError": aur_error,
    }


def search_repo(query: str, inst: dict, limit: int):
    terms = [t for t in query.strip().split() if t]
    if not terms:
        return []
    # Escape regex metacharacters so user queries behave predictably
    args = ["pacman", "-Ss", "--"] + [re.escape(t) for t in terms]
    out = run_cmd(args, accepted=(0, 1))
    results = []
    lines = out.splitlines()
    i = 0
    while i < len(lines):
        header = lines[i]
        desc = lines[i + 1].strip() if i + 1 < len(lines) and lines[i + 1].startswith(" ") else ""
        i += 2 if (i + 1 < len(lines) and lines[i + 1].startswith(" ")) else 1
        m = re.match(r"^([^/\s]+)/([^\s]+)\s+([^\s]+)(.*)$", header)
        if not m:
            continue
        repo, name, version = m.group(1), m.group(2), m.group(3)
        q_lower = query.strip().lower()
        score = 0
        nl = name.lower()
        if nl == q_lower:
            score = 100
        elif nl.startswith(q_lower):
            score = 70
        elif q_lower in nl:
            score = 45
        else:
            score = 15
        if name in inst:
            score += 5
        results.append({
            "name": name,
            "version": version,
            "repo": repo,
            "source": "repo",
            "category": repo.capitalize(),
            "description": desc,
            "installed": name in inst,
            "installedVersion": inst.get(name, ""),
            "votes": 0,
            "popularity": 0,
            "accent": accent_for_name(name),
            "initials": initials_for_name(name),
            "_score": score,
        })
    results.sort(key=lambda r: (-r["_score"], r["name"].lower()))
    for r in results:
        r.pop("_score", None)
    return results[:limit]


def search_aur(query: str, inst: dict, limit: int):
    q = query.strip()
    if len(q) < 2:
        return []
    encoded = urllib.parse.quote(q, safe="")
    rows = fetch_aur_json(f"/search/{encoded}?by=name-desc", timeout=10)
    q_lower = q.lower()
    out = []
    for r in rows:
        name = str(r.get("Name") or "")
        if not name:
            continue
        nl = name.lower()
        pop = float(r.get("Popularity") or 0)
        votes = int(r.get("NumVotes") or 0)
        exact = 1000.0 if nl == q_lower else (300.0 if nl.startswith(q_lower) else 0.0)
        out.append({
            "name": name,
            "version": str(r.get("Version") or ""),
            "repo": "aur",
            "source": "aur",
            "category": "AUR",
            "description": str(r.get("Description") or ""),
            "installed": name in inst,
            "installedVersion": inst.get(name, ""),
            "votes": votes,
            "popularity": round(pop, 2),
            "maintainer": str(r.get("Maintainer") or "Orphaned"),
            "url": str(r.get("URL") or ""),
            "outOfDate": bool(r.get("OutOfDate")),
            "accent": accent_for_name(name),
            "initials": initials_for_name(name),
            "_score": exact + pop * 10.0 + min(votes, 500) * 0.1,
        })
    out.sort(key=lambda r: (-r["_score"], r["name"].lower()))
    for r in out:
        r.pop("_score", None)
    return out[:limit]


def cmd_search(query: str, source: str, limit: int):
    q = query.strip()
    if not q:
        return {"ok": True, "query": "", "results": [], "repoCount": 0, "aurCount": 0, "aurError": ""}
    inst = installed_map()
    repo_results = []
    aur_results = []
    aur_error = ""

    with concurrent.futures.ThreadPoolExecutor(max_workers=2) as pool:
        f_repo = pool.submit(search_repo, q, inst, limit) if source in ("all", "repo") else None
        f_aur = pool.submit(search_aur, q, inst, limit) if source in ("all", "aur") else None
        if f_repo:
            try:
                repo_results = f_repo.result()
            except Exception:
                repo_results = []
        if f_aur:
            try:
                aur_results = f_aur.result()
            except Exception as exc:
                aur_error = str(exc)

    seen = set()
    merged = []
    # Official/Omarchy repo matches come first (exact matches at top), then AUR
    q_lower = q.lower()
    exact_first = []
    rest = []
    for item in repo_results + aur_results:
        if item["name"] in seen:
            continue
        seen.add(item["name"])
        if item["name"].lower() == q_lower:
            exact_first.append(item)
        else:
            rest.append(item)
    merged = (exact_first + rest)[:limit]
    return {
        "ok": True,
        "query": q,
        "results": merged,
        "repoCount": len(repo_results),
        "aurCount": len(aur_results),
        "aurError": aur_error,
    }


def cmd_installed(filter_mode: str, query: str):
    foreign = set(foreign_map().keys())
    raw = run_cmd(["pacman", "-Qi"], accepted=(0, 1))
    blocks = parse_pacman_info_blocks(raw)
    packages = []
    for f in blocks:
        name = f["Name"]
        depends = parse_list_field(f.get("Depends On", ""))
        provides = parse_list_field(f.get("Provides", ""))
        req_by = parse_list_field(f.get("Required By", ""))
        is_foreign = name in foreign
        packages.append({
            "name": name,
            "version": f.get("Version", ""),
            "description": f.get("Description", ""),
            "size": f.get("Installed Size", "Unknown"),
            "explicit": f.get("Install Reason") == "Explicitly installed",
            "source": "aur" if is_foreign else "repo",
            "repo": "aur" if is_foreign else "repo",
            "origin": "AUR" if is_foreign else "Repository",
            "installedAt": f.get("Install Date", ""),
            "url": f.get("URL", ""),
            "licenses": f.get("Licenses", ""),
            "depends": depends,
            "provides": provides,
            "requiredBy": req_by,
            "installed": True,
            "accent": accent_for_name(name),
            "initials": initials_for_name(name),
        })

    bundled, critical = package_safety_sets(packages)
    q = query.strip().lower()
    counts = {"all": len(packages), "explicit": 0, "aur": 0, "bundled": 0}
    filtered = []
    for pkg in packages:
        is_bundled = pkg["name"] in bundled
        is_critical = pkg["name"] in critical
        pkg["bundled"] = is_bundled
        pkg["critical"] = is_critical
        if is_critical:
            pkg["removable"] = False
            pkg["blockedReason"] = "Core system package protected from removal"
        elif pkg["requiredBy"]:
            pkg["removable"] = False
            pkg["blockedReason"] = "Required by: " + ", ".join(pkg["requiredBy"][:4])
        else:
            pkg["removable"] = True
            pkg["blockedReason"] = ""

        if pkg["explicit"]:
            counts["explicit"] += 1
        if pkg["source"] == "aur":
            counts["aur"] += 1
        if is_bundled:
            counts["bundled"] += 1

        if filter_mode == "explicit" and not pkg["explicit"]:
            continue
        if filter_mode == "aur" and pkg["source"] != "aur":
            continue
        if filter_mode == "bundled" and not is_bundled:
            continue
        if q and q not in pkg["name"].lower() and q not in pkg["description"].lower():
            continue
        # Strip heavy dependency arrays from list view to keep JSON snappy
        filtered.append({
            "name": pkg["name"],
            "version": pkg["version"],
            "description": pkg["description"],
            "size": pkg["size"],
            "explicit": pkg["explicit"],
            "source": pkg["source"],
            "repo": pkg["repo"],
            "origin": pkg["origin"],
            "installedAt": pkg["installedAt"],
            "bundled": pkg["bundled"],
            "critical": pkg["critical"],
            "removable": pkg["removable"],
            "blockedReason": pkg["blockedReason"],
            "installed": True,
            "accent": pkg["accent"],
            "initials": pkg["initials"],
        })

    # Explicit user-installed packages first, then alphabetical
    filtered.sort(key=lambda p: (not p["explicit"], p["name"].lower()))
    return {
        "ok": True,
        "counts": counts,
        "total": len(filtered),
        "packages": filtered[:250],
    }


def cmd_info(name: str, source_hint: str):
    if not PKG_NAME_RE.match(name):
        raise ValueError("Invalid package name")

    inst = installed_map()
    foreign = foreign_map()
    is_installed = name in inst
    is_foreign = name in foreign

    info = {
        "name": name,
        "version": inst.get(name, ""),
        "installedVersion": inst.get(name, ""),
        "installed": is_installed,
        "source": "aur" if (source_hint == "aur" or is_foreign) else "repo",
        "repo": "aur" if (source_hint == "aur" or is_foreign) else "",
        "description": "",
        "url": "",
        "aurUrl": "",
        "licenses": "",
        "maintainer": "",
        "size": "",
        "downloadSize": "",
        "installedAt": "",
        "architecture": "",
        "depends": [],
        "optDepends": [],
        "requiredBy": [],
        "votes": 0,
        "popularity": 0,
        "outOfDate": False,
        "bundled": False,
        "critical": False,
        "removable": False,
        "blockedReason": "",
        "accent": accent_for_name(name),
        "initials": initials_for_name(name),
    }

    if is_installed:
        raw = run_cmd(["pacman", "-Qi", "--", name], accepted=(0, 1))
        blocks = parse_pacman_info_blocks(raw)
        if blocks:
            f = blocks[0]
            info["version"] = f.get("Version", info["version"])
            info["installedVersion"] = info["version"]
            info["description"] = f.get("Description", "")
            info["url"] = f.get("URL", "")
            info["licenses"] = f.get("Licenses", "")
            info["maintainer"] = f.get("Packager", "")
            info["size"] = f.get("Installed Size", "")
            info["installedAt"] = f.get("Install Date", "")
            info["architecture"] = f.get("Architecture", "")
            info["depends"] = parse_list_field(f.get("Depends On", ""))
            info["requiredBy"] = parse_list_field(f.get("Required By", ""))
            # Quick safety check for this installed package
            all_raw = run_cmd(["pacman", "-Qi"], accepted=(0, 1))
            all_pkgs = [{
                "name": b["Name"],
                "depends": parse_list_field(b.get("Depends On", "")),
                "provides": parse_list_field(b.get("Provides", "")),
            } for b in parse_pacman_info_blocks(all_raw)]
            bundled, critical = package_safety_sets(all_pkgs)
            info["bundled"] = name in bundled
            info["critical"] = name in critical
            if info["critical"]:
                info["removable"] = False
                info["blockedReason"] = "Core system package protected from removal"
            elif info["requiredBy"]:
                info["removable"] = False
                info["blockedReason"] = "Required by: " + ", ".join(info["requiredBy"][:5])
            else:
                info["removable"] = True

    # Try sync repo metadata
    if source_hint != "aur":
        try:
            raw_si = run_cmd(["pacman", "-Si", "--", name], accepted=(0, 1))
            blocks = parse_pacman_info_blocks(raw_si)
            if blocks:
                f = blocks[0]
                info["source"] = "repo"
                info["repo"] = f.get("Repository", "extra")
                info["version"] = f.get("Version", info["version"])
                if not info["description"]:
                    info["description"] = f.get("Description", "")
                if not info["url"]:
                    info["url"] = f.get("URL", "")
                if not info["licenses"]:
                    info["licenses"] = f.get("Licenses", "")
                if not info["maintainer"]:
                    info["maintainer"] = f.get("Packager", "")
                if not info["size"]:
                    info["size"] = f.get("Installed Size", "")
                info["downloadSize"] = f.get("Download Size", "")
                if not info["architecture"]:
                    info["architecture"] = f.get("Architecture", "")
                if not info["depends"]:
                    info["depends"] = parse_list_field(f.get("Depends On", ""))
        except Exception:
            pass

    # If AUR (or not found in sync repos), query AUR RPC v5
    if info["repo"] == "" or info["source"] == "aur" or is_foreign:
        try:
            q = "?" + urllib.parse.urlencode([("arg[]", name)])
            rows = fetch_aur_json("/info" + q, timeout=10)
            if rows:
                r = rows[0]
                info["source"] = "aur"
                info["repo"] = "aur"
                info["version"] = str(r.get("Version") or info["version"])
                info["description"] = str(r.get("Description") or info["description"])
                info["url"] = str(r.get("URL") or info["url"])
                info["aurUrl"] = f"https://aur.archlinux.org/packages/{urllib.parse.quote(name)}"
                lics = r.get("License") or []
                if isinstance(lics, list) and lics:
                    info["licenses"] = ", ".join(str(x) for x in lics)
                info["maintainer"] = str(r.get("Maintainer") or info["maintainer"] or "Orphaned")
                info["votes"] = int(r.get("NumVotes") or 0)
                info["popularity"] = round(float(r.get("Popularity") or 0), 2)
                info["outOfDate"] = bool(r.get("OutOfDate"))
                deps = r.get("Depends") or []
                if isinstance(deps, list) and deps and not info["depends"]:
                    info["depends"] = [str(d) for d in deps]
                opt = r.get("OptDepends") or []
                if isinstance(opt, list) and opt:
                    info["optDepends"] = [str(d) for d in opt[:8]]
        except Exception:
            pass

    # Compute update availability if installed and remote version is newer
    info["updateAvailable"] = False
    if info["installed"] and info["installedVersion"] and info["version"] and info["version"] != info["installedVersion"]:
        try:
            cmp_val = int(run_cmd(["vercmp", info["version"], info["installedVersion"]]).strip())
            info["updateAvailable"] = cmp_val > 0
        except Exception:
            pass

    return {"ok": True, "package": info}


def check_repo_updates():
    out = run_cmd(["checkupdates", "--nocolor"], timeout=60, accepted=(0, 2))
    items = []
    for line in out.splitlines():
        parts = line.split()
        if len(parts) >= 4 and parts[2] == "->":
            items.append({
                "name": parts[0],
                "oldVersion": parts[1],
                "newVersion": parts[3],
                "source": "repo",
                "repo": "Repository",
                "accent": accent_for_name(parts[0]),
                "initials": initials_for_name(parts[0]),
            })
    return items


def check_aur_updates():
    foreign = foreign_map()
    if not foreign:
        return []
    names = list(foreign.keys())
    available = {}
    for start in range(0, len(names), 100):
        batch = names[start:start + 100]
        q = "?" + urllib.parse.urlencode([("arg[]", n) for n in batch])
        for r in fetch_aur_json("/info" + q, timeout=15):
            if r.get("Name") and r.get("Version"):
                available[r["Name"]] = str(r["Version"])

    items = []
    for name, remote_ver in available.items():
        local_ver = foreign.get(name, "")
        if not local_ver or remote_ver == local_ver:
            continue
        try:
            if int(run_cmd(["vercmp", remote_ver, local_ver]).strip()) > 0:
                items.append({
                    "name": name,
                    "oldVersion": local_ver,
                    "newVersion": remote_ver,
                    "source": "aur",
                    "repo": "AUR",
                    "accent": accent_for_name(name),
                    "initials": initials_for_name(name),
                })
        except Exception:
            pass
    items.sort(key=lambda i: i["name"].lower())
    return items


def cmd_updates(force: bool):
    if not force and UPDATES_CACHE.is_file():
        try:
            cached = json.loads(UPDATES_CACHE.read_text())
            if time.time() - float(cached.get("checkedAt", 0)) < UPDATES_TTL:
                cached["cached"] = True
                return cached
        except Exception:
            pass

    repo_items, repo_err = [], ""
    aur_items, aur_err = [], ""
    omarchy_ver = ""
    try:
        omarchy_ver = run_cmd(["omarchy", "version"], timeout=5).strip()
    except Exception:
        omarchy_ver = ""

    with concurrent.futures.ThreadPoolExecutor(max_workers=2) as pool:
        fr = pool.submit(check_repo_updates)
        fa = pool.submit(check_aur_updates)
        try:
            repo_items = fr.result()
        except Exception as exc:
            repo_err = str(exc)
        try:
            aur_items = fa.result()
        except Exception as exc:
            aur_err = str(exc)

    payload = {
        "ok": True,
        "cached": False,
        "checkedAt": int(time.time()),
        "omarchyVersion": omarchy_ver,
        "repoUpdates": repo_items,
        "aurUpdates": aur_items,
        "totalCount": len(repo_items) + len(aur_items),
        "repoError": repo_err,
        "aurError": aur_err,
    }
    try:
        CACHE_DIR.mkdir(parents=True, exist_ok=True, mode=0o700)
        UPDATES_CACHE.write_text(json.dumps(payload))
    except OSError:
        pass
    return payload


def main():
    parser = argparse.ArgumentParser(description="Omarchy App Store package helper")
    sub = parser.add_subparsers(dest="cmd", required=True)
    sub.add_parser("featured")

    p_search = sub.add_parser("search")
    p_search.add_argument("query")
    p_search.add_argument("--source", choices=("all", "repo", "aur"), default="all")
    p_search.add_argument("--limit", type=int, default=60)

    p_inst = sub.add_parser("installed")
    p_inst.add_argument("--filter", choices=("all", "explicit", "aur", "bundled"), default="explicit")
    p_inst.add_argument("--query", default="")

    p_info = sub.add_parser("info")
    p_info.add_argument("name")
    p_info.add_argument("--source", choices=("auto", "repo", "aur"), default="auto")

    p_upd = sub.add_parser("updates")
    p_upd.add_argument("--force", action="store_true")

    args = parser.parse_args()
    try:
        if args.cmd == "featured":
            out = cmd_featured()
        elif args.cmd == "search":
            out = cmd_search(args.query, args.source, max(1, min(args.limit, 120)))
        elif args.cmd == "installed":
            out = cmd_installed(args.filter, args.query)
        elif args.cmd == "info":
            out = cmd_info(args.name, args.source)
        elif args.cmd == "updates":
            out = cmd_updates(args.force)
        else:
            out = {"ok": False, "error": "Unknown command"}
        sys.stdout.write(json.dumps(out))
        return 0
    except Exception as exc:
        sys.stdout.write(json.dumps({"ok": False, "error": str(exc)}))
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
