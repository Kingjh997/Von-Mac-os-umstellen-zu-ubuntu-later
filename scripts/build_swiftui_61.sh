#!/usr/bin/env bash
# Build the original SwiftUI counter using Swift 6.1 and an authorized Xcode 16.3 Darwin SDK.
# Does not copy or upload an SDK or signing material.
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
bundle="${1:?Usage: bash scripts/build_swiftui_61.sh /path/to/darwin.artifactbundle}"
bundle="$(cd "$bundle" && pwd)"
sdkdir="$bundle/Developer/Platforms/iPhoneOS.platform/Developer/SDKs/iPhoneOS18.4.sdk"
version="$(swift --version)"
printf '%s\n' "$version"
[[ "$version" =~ Swift\ version\ 6\.1([.[:space:]]|$) ]] || { echo "Expected Swift 6.1.x" >&2; exit 1; }
[[ -f "$bundle/swift-sdk.json" && -d "$sdkdir" ]] || { echo "Expected Darwin SDK generated from Xcode 16.3 (iPhoneOS18.4.sdk)" >&2; exit 1; }
[[ -f "$sdkdir/System/Library/Frameworks/SwiftUI.framework/Modules/SwiftUI.swiftmodule/arm64-apple-ios.swiftinterface" ]] || { echo "Missing iOS SwiftUI interface" >&2; exit 1; }

out="${OUTPUT_DIR:-$root/dist-swiftui-61}"
mkdir -p "$out"
out="$(cd "$out" && pwd)"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/pkg/Sources/HelloSwiftUI" "$work/sdks"
ln -s "$bundle" "$work/sdks/darwin.artifactbundle"
cp "$root/swiftui-test/HelloSwiftUIApp.swift" "$work/pkg/Sources/HelloSwiftUI/"
cat > "$work/pkg/Package.swift" <<'SWIFT'
// swift-tools-version: 6.1
import PackageDescription
let package = Package(
    name: "HelloSwiftUI",
    platforms: [.iOS(.v15)],
    products: [.executable(name: "HelloSwiftUI", targets: ["HelloSwiftUI"])],
    targets: [.executableTarget(name: "HelloSwiftUI")]
)
SWIFT
flags=(--package-path "$work/pkg" --swift-sdks-path "$work/sdks" --swift-sdk arm64-apple-ios --configuration release)
swift build "${flags[@]}"
bin="$(swift build "${flags[@]}" --show-bin-path)/HelloSwiftUI"
test -f "$bin"

app="$out/HelloSwiftUI.app"
mkdir -p "$app"
cp "$bin" "$app/HelloSwiftUI"
chmod 755 "$app/HelloSwiftUI"
python3 "$root/scripts/verify_swiftui_app.py" "$app/HelloSwiftUI"
python3 - "$app/HelloSwiftUI" "$root/swiftui-test/Info.plist" "$app/Info.plist" <<'PY'
import plistlib, struct, sys
from pathlib import Path
data = Path(sys.argv[1]).read_bytes()
pos = 32
sdks = []
for _ in range(struct.unpack_from("<I", data, 16)[0]):
    cmd, size = struct.unpack_from("<II", data, pos)
    if cmd == 0x32:
        _, minimum, sdk = struct.unpack_from("<III", data, pos + 8)
        sdks.append(sdk)
        if minimum > 0x120500:
            raise SystemExit("Deployment target is newer than iOS 18.5")
    pos += size
if sdks != [0x120400]:
    raise SystemExit(f"Expected Mach-O SDK version 18.4; got {sdks}")
with open(sys.argv[2], "rb") as f:
    pl = plistlib.load(f)
pl["CFBundleIdentifier"] += ".swift61"
pl["CFBundleDisplayName"] = "SwiftUI 6.1 Test"
with open(sys.argv[3], "wb") as f:
    plistlib.dump(pl, f)
print("PASS: SDK 18.4, device target <= 18.5")
PY
python3 "$root/scripts/ipa_tool.py" create "$app" --output "$out/HelloSwiftUI-Swift61-iOS184-unsigned.ipa"
python3 "$root/scripts/ipa_tool.py" validate "$out/HelloSwiftUI-Swift61-iOS184-unsigned.ipa" --output "$out/validation"
