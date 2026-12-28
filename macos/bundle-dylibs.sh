#!/bin/bash
# Copy the x86_64 dylibs Wine needs at runtime (FreeType, GnuTLS, Vulkan loader, MoltenVK)
# and everything they reference through @loader_path into a standalone folder.
# Usage: bundle-dylibs.sh <source lib dir> <destination dir>
# Example: bundle-dylibs.sh "/Applications/Wine Devel.app/Contents/Resources/wine/lib" ../x86libs
set -e
SRC=$1; DST=$2
mkdir -p "$DST"
todo=(libfreetype.6.dylib libgnutls.30.dylib libvulkan.1.dylib libMoltenVK.dylib)
seen=" "
while [ ${#todo[@]} -gt 0 ]; do
  lib=${todo[0]}; todo=("${todo[@]:1}")
  case "$seen" in *" $lib "*) continue ;; esac
  seen="$seen$lib "
  [ -e "$SRC/$lib" ] || { echo "missing: $lib" >&2; exit 1; }
  cp -L "$SRC/$lib" "$DST/"
  for dep in $(otool -L "$SRC/$lib" | tail -n +2 | awk '{print $1}' | grep '^@loader_path/' | sed 's|^@loader_path/||'); do
    todo+=("$dep")
  done
done
# unversioned names for linking when building Wine
ln -sf libfreetype.6.dylib "$DST/libfreetype.dylib"
ln -sf libgnutls.30.dylib "$DST/libgnutls.dylib"
ln -sf libvulkan.1.dylib "$DST/libvulkan.dylib"
echo "copied $(echo $seen | wc -w | tr -d ' ') libraries to $DST"
