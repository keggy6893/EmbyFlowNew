#!/bin/bash
# Baut shairport-sync (klassisches AirPlay) statisch mit musl fuer ARM.
# Aufruf: build_airplay.sh arm|arm64
set -e
ARCH="$1"
case "$ARCH" in
  arm)   TGT=arm-linux-musleabihf; HOST=arm-linux-musleabihf; CPU="-mcpu=generic+v7a" ;;
  arm64) TGT=aarch64-linux-musl;   HOST=aarch64-linux-musl;   CPU="" ;;
  *) echo "arm oder arm64"; exit 1 ;;
esac
B=/home/claude/build
SRC=$B/src
OUT=$B/out/$ARCH
PFX=$B/prefix/$ARCH
W=$B/wrap/$ARCH
mkdir -p "$OUT" "$PFX" "$W"
cat > "$W/cc" <<EOF
#!/bin/sh
exec python3 -m ziglang cc -target $TGT $CPU "\$@"
EOF
cat > "$W/c++" <<EOF
#!/bin/sh
exec python3 -m ziglang c++ -target $TGT $CPU "\$@"
EOF
cat > "$W/ar" <<'EOF'
#!/bin/sh
exec python3 -m ziglang ar "$@"
EOF
cat > "$W/ranlib" <<'EOF'
#!/bin/sh
exec python3 -m ziglang ranlib "$@"
EOF
chmod +x "$W"/*
export CC="$W/cc" CXX="$W/c++" AR="$W/ar" RANLIB="$W/ranlib"
export CFLAGS="-Os -ffunction-sections -fdata-sections" LDFLAGS="-static -Wl,--gc-sections -s"
export PKG_CONFIG_PATH="$PFX/lib/pkgconfig" PKG_CONFIG_LIBDIR="$PFX/lib/pkgconfig"
J=2

# mbedtls
if [ ! -f "$PFX/lib/libmbedtls.a" ]; then
  rm -rf "$B/w/$ARCH/mbedtls"; mkdir -p "$B/w/$ARCH"; cp -r "$SRC/mbedtls" "$B/w/$ARCH/mbedtls"
  ( cd "$B/w/$ARCH/mbedtls" && make -j$J lib CC="$CC" AR="$AR" CFLAGS="$CFLAGS" >/dev/null && \
    make install DESTDIR="$PFX" >/dev/null 2>&1 || true
    mkdir -p "$PFX/lib" "$PFX/include"; cp library/*.a "$PFX/lib/"; cp -r include/mbedtls include/psa "$PFX/include/" )
fi
# popt
if [ ! -f "$PFX/lib/libpopt.a" ]; then
  rm -rf "$B/w/$ARCH/popt"; cp -r "$SRC/popt" "$B/w/$ARCH/popt"
  ( cd "$B/w/$ARCH/popt" && mkdir -p bld && cd bld && \
    cmake .. -DCMAKE_SYSTEM_NAME=Linux -DCMAKE_C_COMPILER="$CC" -DCMAKE_AR="$AR" -DCMAKE_RANLIB="$RANLIB" \
      -DCMAKE_INSTALL_PREFIX="$PFX" -DBUILD_SHARED_LIBS=OFF -DPOPT_BUILD_TESTS=OFF -DCMAKE_BUILD_TYPE=MinSizeRel \
      > "$OUT/popt.log" 2>&1 && make -j$J >> "$OUT/popt.log" 2>&1 && make install >> "$OUT/popt.log" 2>&1 \
    || { tail -20 "$OUT/popt.log"; exit 1; } )
  # popt baut nur SHARED -> aus den Objektdateien ein statisches Archiv machen
  "$AR" rcs "$PFX/lib/libpopt.a" "$B/w/$ARCH/popt/bld/src/CMakeFiles/popt.dir/"*.o
  rm -f "$PFX"/lib/libpopt.so*
  cp "$SRC/popt/src/popt.h" "$PFX/include/"
fi
# libconfig
if [ ! -f "$PFX/lib/libconfig.a" ]; then
  rm -rf "$B/w/$ARCH/libconfig"; cp -r "$SRC/libconfig" "$B/w/$ARCH/libconfig"
  ( cd "$B/w/$ARCH/libconfig" && ( [ -x configure ] || autoreconf -fi >/dev/null 2>&1 ) && \
    ./configure --host=$HOST --prefix="$PFX" --disable-shared --enable-static --disable-cxx --disable-examples \
      --disable-tests >/dev/null && make -j$J -C lib >/dev/null && make -C lib install >/dev/null && \
    ( make install-pkgconfigDATA >/dev/null 2>&1 || true ) )
fi
# shairport-sync
rm -rf "$B/w/$ARCH/sps"; cp -r "$SRC/shairport-sync" "$B/w/$ARCH/sps"
cd "$B/w/$ARCH/sps"
autoreconf -fi >/dev/null 2>&1
CFLAGS="$CFLAGS -I$PFX/include" LDFLAGS="$LDFLAGS -L$PFX/lib" \
./configure --host=$HOST --with-pkg-config=no --with-ssl=mbedtls --with-tinysvcmdns --with-pipe --with-stdout \
  --with-metadata --without-ffmpeg --with-hammerton --without-alsa --without-configfiles --without-create-user-group \
  --sysconfdir=/etc > "$OUT/configure.log" 2>&1 || { tail -30 "$OUT/configure.log"; exit 1; }
make -j$J > "$OUT/make.log" 2>&1 || { tail -40 "$OUT/make.log"; exit 1; }
cp shairport-sync "$OUT/shairport-sync"
file "$OUT/shairport-sync"
ls -la "$OUT/shairport-sync"
