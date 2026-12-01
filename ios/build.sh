#!/usr/bin/env bash
set -euo pipefail

# Compila, firma con ldid y empaqueta Expressive Web Files para iOS (arm64, iOS 15+)
# sin requerir Xcode, usando iPhoneOS15.6.sdk + Apple clang + ldid.

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
SDK_DIR="$SCRIPT_DIR/.sdk"
SDK_PATH="$SDK_DIR/iPhoneOS15.6.sdk"
SDK_TARBALL="$SDK_DIR/iPhoneOS15.6.sdk.tar.xz"
SDK_URL="https://github.com/theos/sdks/releases/download/master-146e41f/iPhoneOS15.6.sdk.tar.xz"

BUILD_DIR="$SCRIPT_DIR/build"
PAYLOAD_DIR="$BUILD_DIR/Payload"
APP_BUNDLE="$PAYLOAD_DIR/ExpressiveWebFiles.app"
IPA_PATH="$BUILD_DIR/ExpressiveWebFiles.ipa"

VERSION_FILE="$ROOT_DIR/VERSION"
VERSION="$(tr -d '[:space:]' < "$VERSION_FILE")"
IFS='.' read -r V_MAJ V_MIN V_PAT <<< "$VERSION"
BUILD_NUM="$((V_MAJ * 10000 + V_MIN * 100 + V_PAT))"

echo "==> Expressive Web Files iOS build v$VERSION ($BUILD_NUM)"

# 1. Descargar iPhoneOS15.6.sdk si falta
if [ ! -d "$SDK_PATH/System/Library/Frameworks/UIKit.framework" ]; then
    echo "==> Descargando iPhoneOS15.6.sdk..."
    mkdir -p "$SDK_DIR"
    curl -fsSL "$SDK_URL" -o "$SDK_TARBALL"
    tar -xf "$SDK_TARBALL" -C "$SDK_DIR"
    rm -f "$SDK_TARBALL"
fi

if ! command -v ldid >/dev/null 2>&1; then
    echo "Error: falta 'ldid' en PATH (brew install ldid)." >&2
    exit 1
fi

# 2. Preparar bundle
rm -rf "$BUILD_DIR"
mkdir -p "$APP_BUNDLE" "$BUILD_DIR/obj"

# 3. Generar iconos PNG Material 3 Expressive (120x120, 180x180, 152x152) sin dependencias externas
python3 - "$APP_BUNDLE" <<'PYEOF'
import math, os, struct, sys, zlib

out_dir = sys.argv[1]

def write_png(path, size):
    rows = []
    cx = cy = (size - 1) / 2.0
    r_outer = size * 0.44
    for y in range(size):
        row = bytearray([0])
        for x in range(size):
            # Fondo degradado teal oscuro (#004F58 -> #006874)
            t = (x + y) / (2.0 * size)
            bg_r = int(0 + t * 0)
            bg_g = int(79 + t * 38)
            bg_b = int(88 + t * 44)
            r, g, b = bg_r, bg_g, bg_b

            dx = x - cx
            dy = y - cy
            # Squircle suave central (#97F0FF) con nucleo oscuro (#00363D)
            dist_sq = (abs(dx) / (size * 0.27)) ** 3.2 + (abs(dy) / (size * 0.27)) ** 3.2
            if dist_sq <= 1.0:
                r, g, b = 151, 240, 255
                # Forma de carpeta/onda interior
                if -size*0.11 <= dx <= size*0.11 and -size*0.07 <= dy <= size*0.10:
                    r, g, b = 0, 54, 61
                elif -size*0.11 <= dx <= -size*0.01 and -size*0.11 <= dy <= -size*0.06:
                    r, g, b = 0, 54, 61
                # Punto de senal Wi-Fi superior derecha
                if (dx - size*0.12)**2 + (dy + size*0.12)**2 <= (size*0.045)**2:
                    r, g, b = 0, 104, 116
            elif abs(math.hypot(dx, dy) - r_outer * 0.88) <= size * 0.018:
                r, g, b = 185, 244, 255

            row.extend((r, g, b, 255))
        rows.append(bytes(row))

    raw = b"".join(rows)
    def chunk(tag, data):
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data) & 0xffffffff)
    ihdr = struct.pack(">IIBBBBB", size, size, 8, 6, 0, 0, 0)
    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b"")
    with open(path, "wb") as f:
        f.write(png)

write_png(os.path.join(out_dir, "AppIcon60x60@2x.png"), 120)
write_png(os.path.join(out_dir, "AppIcon60x60@3x.png"), 180)
write_png(os.path.join(out_dir, "AppIcon76x76@2x.png"), 152)
PYEOF

# 4. Compilar todos los .m para arm64 iOS 15.0+
CFLAGS=(
    -arch arm64
    -target arm64-apple-ios15.0
    -isysroot "$SDK_PATH"
    -miphoneos-version-min=15.0
    -fobjc-arc
    -fmodules
    -fmodules-cache-path="$BUILD_DIR/modcache"
    -Os
    -Wall
    -Wextra
    -Wno-unused-parameter
    -I"$SCRIPT_DIR/src"
)

OBJS=()
for src in "$SCRIPT_DIR"/src/*.m; do
    base="$(basename "$src" .m)"
    obj="$BUILD_DIR/obj/${base}.o"
    echo "  CC $base.m"
    clang "${CFLAGS[@]}" -c "$src" -o "$obj"
    OBJS+=("$obj")
done

# 5. Enlazar binario arm64
echo "  LD ExpressiveWebFiles"
clang \
    -arch arm64 \
    -target arm64-apple-ios15.0 \
    -isysroot "$SDK_PATH" \
    -miphoneos-version-min=15.0 \
    -fobjc-arc \
    -ObjC \
    -dead_strip \
    -Xlinker -rpath -Xlinker @executable_path/Frameworks \
    -framework Foundation \
    -framework UIKit \
    -framework Photos \
    -framework CoreGraphics \
    -framework CoreImage \
    -framework UniformTypeIdentifiers \
    -framework QuartzCore \
    -framework Metal \
    -framework CoreMotion \
    -framework AVFoundation \
    -framework AVKit \
    -framework ImageIO \
    -framework UserNotifications \
    -lz \
    "${OBJS[@]}" \
    -o "$APP_BUNDLE/ExpressiveWebFiles"

strip -x "$APP_BUNDLE/ExpressiveWebFiles"

# 6. Info.plist y PkgInfo
sed -e "s/__VERSION__/$VERSION/g" -e "s/__BUILD__/$BUILD_NUM/g" \
    "$SCRIPT_DIR/Info.plist" > "$APP_BUNDLE/Info.plist"
printf 'APPL????' > "$APP_BUNDLE/PkgInfo"

# 7. Firma ad-hoc con ldid (compatible con TrollStore / re-firma Sideloadly / AltStore)
echo "  SIGN ldid"
ldid -S"$SCRIPT_DIR/entitlements.plist" "$APP_BUNDLE/ExpressiveWebFiles"

# 8. Empaquetar IPA
echo "  IPA ExpressiveWebFiles.ipa"
(
    cd "$BUILD_DIR"
    zip -qr "$IPA_PATH" Payload
)

# 9. Archivar copia versionada junto a los artefactos del proyecto
ARCHIVE_DIR="$ROOT_DIR/apks/ios/v$VERSION"
mkdir -p "$ARCHIVE_DIR"
cp "$IPA_PATH" "$ARCHIVE_DIR/expressivewebfiles-v${VERSION}-ios.ipa"

echo "==> Build completo:"
echo "    App: $APP_BUNDLE"
echo "    IPA: $IPA_PATH"
echo "    Archivo: $ARCHIVE_DIR/expressivewebfiles-v${VERSION}-ios.ipa"

# 10. Despliegue opcional por USB (--install)
if [[ "${1:-}" == "--install" ]]; then
    echo "==> Intentando instalacion por USB con Apple Configurator (cfgutil)..."
    if [ -x "/Applications/Apple Configurator.app/Contents/MacOS/cfgutil" ]; then
        /Applications/Apple Configurator.app/Contents/MacOS/cfgutil install-app "$IPA_PATH" || true
    else
        echo "cfgutil no disponible."
    fi
fi
