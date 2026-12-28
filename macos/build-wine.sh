#!/bin/bash
# Build Wine for macOS x86_64 on Apple Silicon (cross via clang -arch x86_64).
# Usage: build-wine.sh <source dir> <build dir> <install prefix>
set -e
SRC=$(cd "$1" && pwd); BLD=$2; PREFIX=$3
# Required: LLVM_MINGW (llvm-mingw dir), X86LIBS (x86_64 dylibs: freetype, gnutls, MoltenVK - e.g. Gcenx "Wine Devel.app"/Contents/Resources/wine/lib)
GW=${X86LIBS:?set X86LIBS}; LM=${LLVM_MINGW:?set LLVM_MINGW}
H=/opt/homebrew
export PATH=$LM/bin:$H/opt/bison/bin:$H/opt/flex/bin:$PATH
export MACOSX_DEPLOYMENT_TARGET=10.15
export ac_cv_func_pipe2=no   # Xcode 27: pipe2 makes Wine crash (see Gcenx macports-wine)
export CC="/usr/bin/clang -arch x86_64" OBJC="/usr/bin/clang -arch x86_64" CPPFLAGS="-I$H/include" LDFLAGS="-L$GW"
export FREETYPE_CFLAGS="-I$H/include/freetype2" FREETYPE_LIBS="-L$GW -lfreetype"
export GNUTLS_CFLAGS="-I$H/include" GNUTLS_LIBS="-L$GW -lgnutls"
mkdir -p "$BLD" && cd "$BLD"
if [ ! -f Makefile ]; then
  "$SRC/configure" --build=x86_64-apple-darwin --host=x86_64-apple-darwin --prefix="$PREFIX" \
    --enable-archs=i386,x86_64 --enable-win64 --disable-tests --disable-winebth_sys \
    --without-alsa --without-capi --with-coreaudio --without-dbus --without-ffmpeg --without-fontconfig \
    --with-freetype --with-gettext --without-gettextpo --without-gphoto --with-gnutls --without-gssapi \
    --without-gstreamer --without-inotify --without-krb5 --with-mingw=$LM/bin/clang --without-netapi --without-opengl \
    --without-oss --without-pcap --without-pulse --without-sane --without-sdl --without-udev --without-usb \
    --without-v4l2 --with-vulkan --without-wayland --without-x > configure.log 2>&1
  # macOS 27 otool output confuses configure's soname detection; fix it up.
  sed -i '' -E 's|^#define SONAME_LIBFREETYPE .*|#define SONAME_LIBFREETYPE "libfreetype.6.dylib"|; s|^#define SONAME_LIBGNUTLS .*|#define SONAME_LIBGNUTLS "libgnutls.30.dylib"|; s|^#define SONAME_LIBVULKAN .*|#define SONAME_LIBVULKAN "libvulkan.1.dylib"|; s|^/\* #undef SONAME_LIBMOLTENVK \*/|#define SONAME_LIBMOLTENVK "libMoltenVK.dylib"|' include/config.h
  ln -sf "$GW/libfreetype.6.dylib" libfreetype.6.dylib
  ln -sf "$GW/libfreetype.6.dylib" libfreetype.dylib
fi
make -j10 > make.log 2>&1
make install > install.log 2>&1
echo "built: $("$PREFIX/bin/wine" --version 2>/dev/null || echo '?')"
