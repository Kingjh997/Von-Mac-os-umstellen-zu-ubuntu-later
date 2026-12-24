#!/usr/bin/env bash
# Build the original SwiftUI test on Linux. No macOS commands or signing.
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
toolchain="${IOS_TOOLCHAIN:-$root/theos/toolchain/linux/iphone}"
sdk="${IOS_SDK:-$root/theos/sdks/iPhoneOS16.5.sdk}"
bin="$toolchain/bin"
compiler="$bin/swiftc"
resource="$toolchain/lib/swift"
out="${OUTPUT_DIR:-$root/dist-swiftui}"
app="$out/HelloSwiftUI.app"

[[ -x "$compiler" ]] || { echo "Missing Linux iOS Swift compiler: $compiler" >&2; exit 1; }
[[ -d "$resource/iphoneos" ]] || { echo "Missing iOS Swift runtime modules: $resource/iphoneos" >&2; exit 1; }
[[ -f "$sdk/System/Library/Frameworks/SwiftUI.framework/Modules/SwiftUI.swiftmodule/arm64-apple-ios.swiftinterface" ]] || { echo "SDK lacks the arm64 SwiftUI module." >&2; exit 1; }
export PATH="$bin:$PATH"
"$compiler" --version
mkdir -p "$app"
flags=(-target arm64-apple-ios15.0 -sdk "$sdk" -resource-dir "$resource"
  -module-name HelloSwiftUI -parse-as-library
  -module-cache-path "$out/module-cache")

echo "Type-checking genuine SwiftUI source..."
"$compiler" "${flags[@]}" -typecheck "$root/swiftui-test/HelloSwiftUIApp.swift"
echo "Compiling and linking the iOS app..."
"$compiler" "${flags[@]}" -tools-directory "$bin" -O \
  -emit-executable "$root/swiftui-test/HelloSwiftUIApp.swift" \
  -framework SwiftUI -framework UIKit \
  -Xlinker -rpath -Xlinker /usr/lib/swift \
  -Xlinker -rpath -Xlinker @executable_path/Frameworks \
  -o "$app/HelloSwiftUI"
chmod 755 "$app/HelloSwiftUI"
cp "$root/swiftui-test/Info.plist" "$app/Info.plist"

python3 "$root/scripts/verify_swiftui_app.py" "$app/HelloSwiftUI"
python3 "$root/scripts/ipa_tool.py" create "$app" --output "$out/HelloSwiftUI-Ubuntu-unsigned.ipa"
python3 "$root/scripts/ipa_tool.py" validate "$out/HelloSwiftUI-Ubuntu-unsigned.ipa" --output "$out/validation"
