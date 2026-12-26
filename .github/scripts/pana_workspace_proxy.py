#!/usr/bin/env python3
"""Lightweight local pub repository overlay for running `pana` in a monorepo.

Serves local workspace packages (stripping `resolution: workspace` as `pub
publish` does) at `/api/packages/<pkg>` and `/archives/<pkg>.tar.gz`, while
transparently proxying all other packages to https://pub.dev.
"""

from __future__ import annotations

import gzip
import hashlib
import http.server
import io
import json
import os
import re
import socketserver
import sys
import tarfile
import urllib.error
import urllib.request
from pathlib import Path
from typing import Any

UPSTREAM = "https://pub.dev"
EXCLUDE_DIRS = {
    ".dart_tool",
    ".git",
    ".gradle",
    "build",
    "coverage",
    "ios-sdk",
    "m2repository",
}
EXCLUDE_FILES = {"pubspec_overrides.yaml", "pubspec.lock"}


def _parse_scalar(raw: str) -> Any:
    s = raw.strip()
    if not s:
        return ""
    if (s.startswith("'") and s.endswith("'")) or (
        s.startswith('"') and s.endswith('"')
    ):
        return s[1:-1]
    if s == "true":
        return True
    if s == "false":
        return False
    if s == "null":
        return None
    if re.fullmatch(r"-?\d+", s):
        return int(s)
    return s


def parse_pubspec_yaml(text: str) -> dict[str, Any]:
    """Parse standard pubspec.yaml into a JSON-serializable dict."""
    try:
        import yaml  # type: ignore

        loaded = yaml.safe_load(text)
        if isinstance(loaded, dict):
            return loaded
    except Exception:
        pass

    lines: list[tuple[int, str]] = []
    for raw_line in text.splitlines():
        stripped = raw_line.strip()
        if not stripped or stripped.startswith("#"):
            continue
        indent = len(raw_line) - len(raw_line.lstrip(" "))
        lines.append((indent, stripped))

    def parse_block(idx: int, min_indent: int) -> tuple[Any, int]:
        if idx >= len(lines):
            return {}, idx
        first_indent, first_content = lines[idx]
        if first_content.startswith("- "):
            items: list[Any] = []
            while idx < len(lines):
                ind, content = lines[idx]
                if ind < min_indent or not content.startswith("- "):
                    break
                items.append(_parse_scalar(content[2:]))
                idx += 1
            return items, idx

        result: dict[str, Any] = {}
        while idx < len(lines):
            ind, content = lines[idx]
            if ind < min_indent:
                break
            if content.startswith("- "):
                break
            if ":" not in content:
                idx += 1
                continue
            key, rest = content.split(":", 1)
            key = key.strip()
            rest = rest.strip()
            # Strip trailing inline comments outside quotes
            if rest and not rest.startswith(("'", '"')) and " #" in rest:
                rest = rest.split(" #", 1)[0].strip()
            idx += 1
            if rest:
                result[key] = _parse_scalar(rest)
            elif idx < len(lines) and lines[idx][0] > ind:
                child, idx = parse_block(idx, lines[idx][0])
                result[key] = child
            else:
                result[key] = None
        return result, idx

    parsed, _ = parse_block(0, 0)
    return parsed if isinstance(parsed, dict) else {}


def pack_workspace_package(pkg_dir: Path) -> tuple[dict[str, Any], bytes, str]:
    pubspec_path = pkg_dir / "pubspec.yaml"
    raw_yaml = pubspec_path.read_text(encoding="utf-8")
    pubspec = parse_pubspec_yaml(raw_yaml)
    pubspec.pop("resolution", None)
    pubspec.pop("workspace", None)

    cleaned_yaml = "\n".join(
        line
        for line in raw_yaml.splitlines()
        if not re.match(r"^\s*resolution\s*:\s*workspace\s*$", line)
    ) + "\n"

    buf = io.BytesIO()
    with tarfile.open(fileobj=buf, mode="w:gz") as tar:
        for root, dirs, files in os.walk(pkg_dir):
            dirs[:] = sorted(
                d for d in dirs if d not in EXCLUDE_DIRS and not d.startswith(".")
            )
            rel_root = Path(root).relative_to(pkg_dir)
            for fname in sorted(files):
                if fname in EXCLUDE_FILES or fname.startswith("."):
                    continue
                full_path = Path(root) / fname
                rel_path = (rel_root / fname).as_posix()
                if rel_path == "pubspec.yaml":
                    data = cleaned_yaml.encode("utf-8")
                    info = tarfile.TarInfo(name="pubspec.yaml")
                    info.size = len(data)
                    tar.addfile(info, io.BytesIO(data))
                elif full_path.is_file():
                    tar.add(full_path, arcname=rel_path, recursive=False)
    archive_bytes = buf.getvalue()
    sha256_hex = hashlib.sha256(archive_bytes).hexdigest()
    return pubspec, archive_bytes, sha256_hex


def build_local_registry(workspace_root: Path) -> dict[str, dict[str, Any]]:
    registry: dict[str, dict[str, Any]] = {}
    packages_dir = workspace_root / "packages"
    if not packages_dir.is_dir():
        return registry
    for pkg_dir in sorted(packages_dir.iterdir()):
        pubspec_file = pkg_dir / "pubspec.yaml"
        if not pkg_dir.is_dir() or not pubspec_file.is_file():
            continue
        pubspec, archive_bytes, sha256_hex = pack_workspace_package(pkg_dir)
        name = pubspec.get("name")
        version = pubspec.get("version")
        if not name or not version or pubspec.get("publish_to") == "none":
            continue
        registry[str(name)] = {
            "name": str(name),
            "version": str(version),
            "pubspec": pubspec,
            "archive": archive_bytes,
            "sha256": sha256_hex,
        }
    return registry


def main() -> None:
    args = sys.argv[1:]
    for_publish_pkg: str | None = None
    positional: list[str] = []
    i = 0
    while i < len(args):
        if args[i] == "--for-publish" and i + 1 < len(args):
            for_publish_pkg = args[i + 1]
            i += 2
        else:
            positional.append(args[i])
            i += 1

    workspace_root = Path(positional[0]).resolve()
    port_file = Path(positional[1]) if len(positional) > 1 else None
    registry = build_local_registry(workspace_root)

    class ProxyHandler(http.server.BaseHTTPRequestHandler):
        def log_message(self, format: str, *args: Any) -> None:  # noqa: A002
            return

        def do_GET(self) -> None:
            host = f"http://127.0.0.1:{self.server.server_address[1]}"
            path = self.path.split("?", 1)[0]

            m_pkg = re.fullmatch(r"/api/packages/([a-zA-Z0-9_]+)", path)
            if m_pkg and m_pkg.group(1) in registry:
                pkg_name = m_pkg.group(1)
                if for_publish_pkg and pkg_name == for_publish_pkg:
                    # Report unpublished so `dart pub publish --dry-run` runs
                    # all archive & dependency validators even when this
                    # version is already live on pub.dev.
                    self.send_response(404)
                    self.send_header("Content-Type", "application/json")
                    body = b'{"error":{"code":"NotFound","message":"Not found"}}'
                    self.send_header("Content-Length", str(len(body)))
                    self.end_headers()
                    self.wfile.write(body)
                    return

                entry = registry[pkg_name]
                version_obj = {
                    "version": entry["version"],
                    "pubspec": entry["pubspec"],
                    "archive_url": f"{host}/archives/{entry['name']}-{entry['version']}.tar.gz",
                    "archive_sha256": entry["sha256"],
                }
                payload = json.dumps(
                    {
                        "name": entry["name"],
                        "latest": version_obj,
                        "versions": [version_obj],
                    }
                ).encode("utf-8")
                self.send_response(200)
                self.send_header("Content-Type", "application/vnd.pub.v2+json")
                self.send_header("Content-Length", str(len(payload)))
                self.end_headers()
                self.wfile.write(payload)
                return

            m_arc = re.fullmatch(r"/archives/([a-zA-Z0-9_]+)-.+\.tar\.gz", path)
            if m_arc and m_arc.group(1) in registry:
                data = registry[m_arc.group(1)]["archive"]
                self.send_response(200)
                self.send_header("Content-Type", "application/gzip")
                self.send_header("Content-Length", str(len(data)))
                self.end_headers()
                self.wfile.write(data)
                return

            # Proxy everything else to pub.dev
            upstream_url = f"{UPSTREAM}{self.path}"
            req = urllib.request.Request(
                upstream_url,
                headers={
                    "User-Agent": self.headers.get("User-Agent", "Dart pub"),
                    "Accept": self.headers.get(
                        "Accept", "application/vnd.pub.v2+json"
                    ),
                },
            )
            try:
                with urllib.request.urlopen(req, timeout=30) as resp:
                    body = resp.read()
                    self.send_response(resp.status)
                    ctype = resp.headers.get("Content-Type")
                    if ctype:
                        self.send_header("Content-Type", ctype)
                    encoding = resp.headers.get("Content-Encoding")
                    if encoding:
                        self.send_header("Content-Encoding", encoding)
                    self.send_header("Content-Length", str(len(body)))
                    self.end_headers()
                    self.wfile.write(body)
            except urllib.error.HTTPError as e:
                body = e.read()
                self.send_response(e.code)
                self.send_header("Content-Length", str(len(body)))
                self.end_headers()
                self.wfile.write(body)

    class ThreadedTCPServer(socketserver.ThreadingMixIn, http.server.HTTPServer):
        daemon_threads = True

    server = ThreadedTCPServer(("127.0.0.1", 0), ProxyHandler)
    port = server.server_address[1]
    if port_file is not None:
        port_file.write_text(str(port), encoding="utf-8")
    else:
        print(port, flush=True)

    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass
    finally:
        server.server_close()


if __name__ == "__main__":
    main()
