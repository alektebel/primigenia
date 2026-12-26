#!/bin/sh
# Adds Primigenia to the applications menu, pointing at this folder. Run it again if you move the folder.
here=$(cd "$(dirname "$0")" && pwd)
to=${XDG_DATA_HOME:-$HOME/.local/share}/applications
mkdir -p "$to"
sed -e "s|^Exec=.*|Exec=\"$here/primigenia.x86_64\"|" -e "s|^Icon=.*|Icon=$here/primigenia.png|" "$here/primigenia.desktop" > "$to/primigenia.desktop"
