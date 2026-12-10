#!/usr/bin/env bash
# Hülle für die Lab-Probe (Exit-Code wird durchgereicht)
ps1="$(cygpath -w "$(dirname "$0")/skripte.ps1")"
exec powershell.exe -NoProfile -ExecutionPolicy Bypass -File "$ps1"
