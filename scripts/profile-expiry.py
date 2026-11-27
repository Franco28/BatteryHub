#!/usr/bin/env python3
"""Report local provisioning-profile expiration dates without modifying profiles."""
from datetime import datetime
from pathlib import Path
import plistlib
import subprocess

roots = [Path.home() / "Library/Developer/Xcode/UserData/Provisioning Profiles", Path.home() / "Library/MobileDevice/Provisioning Profiles"]
profiles = sorted({p for root in roots if root.exists() for p in root.glob("*.mobileprovision")})
if not profiles:
    print("No se encontraron perfiles locales. Xcode puede crearlos al firmar.")
for profile in profiles:
    try:
        decoded = subprocess.run(["/usr/bin/security", "cms", "-D", "-i", str(profile)], check=True, capture_output=True).stdout
        info = plistlib.loads(decoded)
        expiration = info.get("ExpirationDate")
        app_id = info.get("Entitlements", {}).get("application-identifier", "desconocido")
        date_text = expiration.isoformat() if isinstance(expiration, datetime) else str(expiration)
        print(f"{profile.name}: {app_id} — vence {date_text}")
    except Exception as exc:
        print(f"{profile.name}: no se pudo leer ({exc})")
