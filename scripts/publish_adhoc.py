#!/usr/bin/env python3
"""Write Ad Hoc OTA manifest and versioned GitHub Pages install files."""

import pathlib
import re
import sys
import urllib.parse


def manifest_xml(ipa_url: str, bundle_id: str, version: str, build: str) -> str:
    return f"""<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>items</key>
  <array>
    <dict>
      <key>assets</key>
      <array>
        <dict>
          <key>kind</key>
          <string>software-package</string>
          <key>url</key>
          <string>{ipa_url}</string>
        </dict>
      </array>
      <key>metadata</key>
      <dict>
        <key>bundle-identifier</key>
        <string>{bundle_id}</string>
        <key>bundle-version</key>
        <string>{version}</string>
        <key>kind</key>
        <string>software</string>
        <key>title</key>
        <string>DayAtlas {version}</string>
      </dict>
    </dict>
  </array>
</dict>
</plist>
"""


def install_page(version: str) -> str:
    manifest = (
        "https://alid67-git.github.io/DayAtlas/adhoc/"
        f"manifest-{version}.plist"
    )
    itms = "itms-services://?action=download-manifest&url=" + urllib.parse.quote(
        manifest, safe=""
    )
    href = itms.replace("&", "&amp;")
    return f"""<!DOCTYPE html>
<html lang="tr">
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1" />
  <meta http-equiv="Cache-Control" content="no-cache, no-store, must-revalidate" />
  <meta http-equiv="Pragma" content="no-cache" />
  <title>DayAtlas {version} — Ad Hoc</title>
  <style>
    :root {{
      --bg: #0f2e28;
      --fg: #f3f7f5;
      --accent: #1f6f5b;
      --muted: #a9c4bb;
      --warn: #f0c674;
    }}
    * {{ box-sizing: border-box; }}
    body {{
      margin: 0;
      min-height: 100vh;
      font-family: "Segoe UI", system-ui, sans-serif;
      color: var(--fg);
      background:
        radial-gradient(1200px 600px at 20% -10%, #1f6f5b55, transparent 60%),
        radial-gradient(900px 500px at 100% 0%, #0b4a3c66, transparent 55%),
        var(--bg);
      display: grid;
      place-items: center;
      padding: 2rem 1.25rem;
    }}
    main {{ width: min(28rem, 100%); text-align: center; }}
    h1 {{
      font-size: clamp(2rem, 8vw, 2.75rem);
      letter-spacing: -0.03em;
      margin: 0 0 0.35rem;
    }}
    .ver {{
      color: var(--warn);
      font-weight: 700;
      margin: 0 0 1rem;
    }}
    p {{ color: var(--muted); line-height: 1.45; margin: 0 0 1rem; }}
    ol {{
      text-align: left;
      color: var(--muted);
      line-height: 1.5;
      margin: 0 0 1.5rem;
      padding-left: 1.25rem;
    }}
    a.install {{
      display: inline-block;
      background: var(--accent);
      color: var(--fg);
      text-decoration: none;
      font-weight: 650;
      padding: 0.95rem 1.4rem;
      border-radius: 0.85rem;
    }}
    small {{
      display: block;
      margin-top: 1.25rem;
      color: var(--muted);
      font-size: 0.85rem;
      line-height: 1.4;
    }}
  </style>
</head>
<body>
  <main>
    <h1>DayAtlas</h1>
    <p class="ver">Sürüm {version} (Ad Hoc)</p>
    <ol>
      <li>Önce eski DayAtlas’ı <strong>sil</strong> (uzun bas → Kaldır).</li>
      <li>Yalnızca <strong>Safari</strong> (Chrome OTA kuramaz).</li>
      <li>Aşağıya bas → Yükle → Ana ekranda açılsın.</li>
      <li><strong>Diğer</strong> sekmesinde sürüm <strong>{version}</strong> olmalı.</li>
    </ol>
    <a class="install" href="{href}">
      {version}’ü Yükle
    </a>
    <small>
      Bu sayfa sürüme özel dosya adları kullanır; eski kurulum önbelleği yeni IPA’yı vermez.<br />
      Gerekirse: Ayarlar → Genel → VPN ve Cihaz Yönetimi → Güven
    </small>
  </main>
</body>
</html>
"""


def redirect_page(version: str) -> str:
    target = f"install-{version}.html"
    return f"""<!DOCTYPE html>
<html lang="tr">
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1" />
  <meta http-equiv="Cache-Control" content="no-cache, no-store, must-revalidate" />
  <meta http-equiv="refresh" content="0; url={target}" />
  <title>DayAtlas — Ad Hoc → {version}</title>
  <script>location.replace("{target}");</script>
</head>
<body>
  <p><a href="{target}">DayAtlas {version} kurulumuna git</a></p>
</body>
</html>
"""


def safe_version(version: str) -> str:
    if not re.fullmatch(r"[0-9]+(?:\.[0-9]+)*", version):
        raise SystemExit(f"unexpected version: {version}")
    return version


def write_manifest(out_dir: str, bundle_id: str, version: str, build: str) -> str:
    version = safe_version(version)
    ipa_url = (
        "https://alid67-git.github.io/DayAtlas/adhoc/"
        f"DayAtlas-{version}.ipa"
    )
    manifest_url = (
        "https://alid67-git.github.io/DayAtlas/adhoc/"
        f"manifest-{version}.plist"
    )
    out = pathlib.Path(out_dir)
    out.mkdir(parents=True, exist_ok=True)
    (out / "manifest.plist").write_text(
        manifest_xml(ipa_url, bundle_id, version, build), encoding="utf-8"
    )
    itms = "itms-services://?action=download-manifest&url=" + urllib.parse.quote(
        manifest_url, safe=""
    )
    install_page_url = (
        f"https://alid67-git.github.io/DayAtlas/install-{version}.html"
    )
    (out / "INSTALL.txt").write_text(
        "DayAtlas Ad Hoc OTA\n"
        f"Version: {version} ({build})\n\n"
        f"1) iPhone Safari: {install_page_url}\n"
        "2) Install\n"
        "3) Settings → General → VPN & Device Management → Trust\n\n"
        f"Direct: {itms}\n",
        encoding="utf-8",
    )
    pathlib.Path("/tmp/DAYATLAS_ITMS_URL.txt").write_text(itms + "\n", encoding="utf-8")
    print("ITMS:", itms)
    print("INSTALL PAGE:", install_page_url)
    return itms


def write_pages(version: str) -> None:
    version = safe_version(version)
    pathlib.Path(f"install-{version}.html").write_text(
        install_page(version), encoding="utf-8"
    )
    pathlib.Path("install-adhoc.html").write_text(
        redirect_page(version), encoding="utf-8"
    )


def main(argv: list[str]) -> None:
    if len(argv) < 2:
        raise SystemExit("usage: publish_adhoc.py manifest|pages ...")
    command = argv[1]
    if command == "manifest":
        if len(argv) != 6:
            raise SystemExit(
                "usage: publish_adhoc.py manifest OUT_DIR BUNDLE_ID VERSION BUILD"
            )
        write_manifest(argv[2], argv[3], argv[4], argv[5])
        return
    if command == "pages":
        if len(argv) != 3:
            raise SystemExit("usage: publish_adhoc.py pages VERSION")
        write_pages(argv[2])
        return
    raise SystemExit(f"unknown command: {command}")


if __name__ == "__main__":
    main(sys.argv)
