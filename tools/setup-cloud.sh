#!/usr/bin/env bash
# Puts PowerShell 7 and Pester in a Linux cloud session, for quick checks before a push.
# Windows-only parts (registry, WPF, apps) are tested by GitHub Actions instead.
set -u
as_root() { if [ "$(id -u)" = 0 ]; then "$@"; else sudo -n "$@"; fi; }
if ! command -v pwsh >/dev/null; then
  . /etc/os-release
  curl -fsSL "https://packages.microsoft.com/config/ubuntu/${VERSION_ID}/packages-microsoft-prod.deb" -o /tmp/ms.deb && as_root dpkg -i /tmp/ms.deb >/dev/null
  as_root apt-get update >/dev/null 2>&1; as_root apt-get install -y powershell >/dev/null 2>&1
fi
command -v pwsh >/dev/null || { echo "PowerShell could not be installed. Carry on: GitHub Actions still runs every check."; exit 0; }
if [ "$(pwsh -NoProfile -c '[int][bool](Get-Module -ListAvailable Pester)')" != 1 ]; then
  v=5.7.1; d="$HOME/.local/share/powershell/Modules/Pester/$v"; mkdir -p "$d"
  curl -fsSL "https://api.nuget.org/v3-flatcontainer/pester/$v/pester.$v.nupkg" -o /tmp/pester.zip && python3 - "$d" <<'PY'
import sys, zipfile, os
d = sys.argv[1]
with zipfile.ZipFile('/tmp/pester.zip') as z:
    for n in z.namelist():
        if n.startswith('tools/') and not n.endswith('/'):
            p = os.path.join(d, n[6:]); os.makedirs(os.path.dirname(p), exist_ok=True)
            open(p, 'wb').write(z.read(n))
PY
fi
pwsh -NoProfile -c '"PowerShell $($PSVersionTable.PSVersion), Pester $((Get-Module -ListAvailable Pester | Select-Object -First 1).Version)"'
