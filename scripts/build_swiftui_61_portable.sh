#!/usr/bin/env bash
# Experimental iPhone-device build; no Mac runner or Apple-account credentials.
# Only the app, never its SDK/toolchains, is packaged in the IPA.
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
work="${SWIFT61_WORK_DIR:-$(mktemp -d)}"
mkdir -p "$work"
work="$(cd "$work" && pwd)"
out="${OUTPUT_DIR:-$root/dist-swiftui-61-portable}"
mkdir -p "$out"
out="$(cd "$out" && pwd)"
[[ "$(uname -m)" = x86_64 ]] || { echo 'Requires Linux x86_64' >&2; exit 1; }
get() {
  local name="$1" url="$2" hash="$3"
  if [[ ! -f "$work/$name" ]]; then
    curl -fL --retry 3 --max-time 300 -o "$work/$name.part" "$url"
    mv "$work/$name.part" "$work/$name"
  fi
  echo "$hash  $work/$name" | sha256sum -c -
}
get swift-linux.tar.gz https://download.swift.org/swift-6.1-release/ubuntu2404/swift-6.1-RELEASE/swift-6.1-RELEASE-ubuntu24.04.tar.gz 57dbe6e85af6813b6013423d406e840bbb5ef14d7ef29eac1bfdb83d33e32c59
get swift-macos.pkg https://download.swift.org/swift-6.1-release/xcode/swift-6.1-RELEASE/swift-6.1-RELEASE-osx.pkg a702d1976c65a3ce4718a101cb3c45f11c96d1611853666c2f45dba523f3d165
get darwin-tools.tar.gz https://github.com/xtool-org/darwin-tools-linux-llvm/releases/download/v1.0.1/toolset-x86_64.tar.gz 58f567cbea08afb89aaee5ca0c2200e6c9fe7c014022fe380f0188e940d8d071
if [[ ! -x "$work/linux/usr/bin/swiftc" ]]; then
  mkdir -p "$work/linux"
  tar -xzf "$work/swift-linux.tar.gz" -C "$work/linux" --strip-components=1
fi
if [[ ! -x "$work/darwin/bin/ld64.lld" ]]; then
  mkdir -p "$work/darwin"
  tar -xzf "$work/darwin-tools.tar.gz" -C "$work/darwin"
fi
swift="$work/linux/usr/bin/swiftc"
"$swift" --version
"$swift" --version | grep -q '^Swift version 6\.1 '
# Pre-existing SDK path may be supplied instead of downloading a repository.
# An SDK supplied by the user must be iPhoneOS18.4.sdk from an authorized source.
if [[ -n "${IOS184_SDK_PATH:-}" ]]; then
  sdk="$(cd "$IOS184_SDK_PATH" && pwd)"
else
  sdkrev=e006ed40fc54e646622695c057bf430cc4babd57
  if [[ ! -d "$work/sdkrepo/.git" ]]; then
    git clone --depth=1 --filter=blob:none --sparse --no-checkout https://github.com/xybp888/iOS-SDKs.git "$work/sdkrepo"
  fi
  if [[ "$(git -C "$work/sdkrepo" rev-parse HEAD)" != "$sdkrev" ]]; then
    git -C "$work/sdkrepo" fetch --depth=1 origin "$sdkrev"
  fi
  git -C "$work/sdkrepo" sparse-checkout set iPhoneOS18.4.sdk
  git -C "$work/sdkrepo" checkout --detach "$sdkrev"
  sdk="$work/sdkrepo/iPhoneOS18.4.sdk"
fi
python3 - "$sdk/SDKSettings.json" <<'PY'
import json,sys
assert json.load(open(sys.argv[1]))['Version']=='18.4', 'Wrong iOS SDK'
PY
test -f "$sdk/System/Library/Frameworks/SwiftUI.framework/Modules/SwiftUI.swiftmodule/arm64-apple-ios.swiftinterface"
# Extract only the needed Apple-platform resources from the official Swift package.
# Keep them separate from the Linux runtime's Clang modules to avoid duplicate Dispatch.
if [[ ! -f "$work/mac-resources/.extracted" ]]; then
  python3 - "$work" <<'PY'
import gzip, os, pathlib, stat, struct, sys, xml.etree.ElementTree as ET, zlib
work=pathlib.Path(sys.argv[1]); base=(work/'mac-resources').resolve();base.mkdir(exist_ok=True)
prefixes=('usr/lib/swift/iphoneos/','usr/lib/swift/shims/','usr/lib/clang/17/lib/darwin/')
with (work/'swift-macos.pkg').open('rb') as f:
    magic,header,_,cl,_,_=struct.unpack('>4sHHQQI',f.read(28)); assert magic==b'xar!'
    f.seek(header); toc=ET.fromstring(zlib.decompress(f.read(cl)))
    payload=next(e for e in toc.findall('.//file') if e.findtext('name')=='Payload')
    f.seek(header+cl+int(payload.findtext('data/offset')))
    g=gzip.GzipFile(fileobj=f)
    while True:
        h=g.read(76); assert len(h)==76 and h[:6]==b'070707', 'Unexpected CPIO header'
        mode=int(h[18:24],8);n=int(h[59:65],8);size=int(h[65:76],8)
        name=g.read(n).rstrip(b'\0').decode().removeprefix('./')
        if name=='TRAILER!!!': break
        rel=pathlib.PurePosixPath(name); assert not rel.is_absolute() and '..' not in rel.parts
        selected=any(name.startswith(p) for p in prefixes) and not rel.name.startswith('._')
        dest=base/name; remaining=size
        if selected and stat.S_ISREG(mode):
            dest.parent.mkdir(parents=True,exist_ok=True)
            with dest.open('wb') as out:
                while remaining:
                    data=g.read(min(remaining, 1024*1024)); assert data; out.write(data);remaining-=len(data)
        elif selected and stat.S_ISLNK(mode):
            target=g.read(size).decode();remaining=0;dest.parent.mkdir(parents=True,exist_ok=True)
            if not os.path.isabs(target) and (dest.parent/target).resolve().is_relative_to(base):os.symlink(target,dest)
        while remaining:
            data=g.read(min(remaining,1024*1024));assert data;remaining-=len(data)
(base/'.extracted').touch()
PY
fi
resources="$work/mac-resources/usr/lib/swift"
[[ -e "$resources/clang" ]] || ln -s "$work/linux/usr/lib/clang/17" "$resources/clang"
[[ -e "$resources/host" ]] || ln -s "$work/linux/usr/lib/swift/host" "$resources/host"
mkdir -p "$work/linux/usr/lib/clang/17/lib/darwin"
cp -a "$work/mac-resources/usr/lib/clang/17/lib/darwin/." "$work/linux/usr/lib/clang/17/lib/darwin/"
sed 's/ARM64 · iOS 15+/ARM64 · iOS 18.4+/' "$root/swiftui-test/HelloSwiftUIApp.swift" > "$work/HelloSwiftUIApp184.swift"
"$swift" -resource-dir "$resources" -target arm64-apple-ios18.4 -parse-as-library -O -sdk "$sdk" -module-cache-path "$work/module-cache" -module-name HelloSwiftUI -emit-object "$work/HelloSwiftUIApp184.swift" -o "$work/HelloSwiftUI184.o"
app="$out/HelloSwiftUI.app"
mkdir -p "$app"
"$work/darwin/bin/ld64.lld" -arch arm64 -platform_version ios 18.4 18.4 -syslibroot "$sdk" -L "$sdk/usr/lib/swift" -L "$resources/iphoneos" "$work/HelloSwiftUI184.o" -lSystem "$work/linux/usr/lib/clang/17/lib/darwin/libclang_rt.ios.a" -o "$app/HelloSwiftUI"
chmod 755 "$app/HelloSwiftUI"
python3 "$root/scripts/verify_swiftui_app.py" "$app/HelloSwiftUI"
python3 - "$app/HelloSwiftUI" "$root/swiftui-test/Info.plist" "$app/Info.plist" <<'PY'
import plistlib,struct,sys
from pathlib import Path
b=Path(sys.argv[1]).read_bytes();n=struct.unpack_from('<I',b,16)[0];p=32;versions=[];deps=[]
for _ in range(n):
 c,s=struct.unpack_from('<II',b,p)
 if c==0x32:versions.append(struct.unpack_from('<3I',b,p+8))
 if c & 0x7fffffff in (0xc,0x18,0x1f,0x23):
  off=struct.unpack_from('<I',b,p+8)[0];deps.append(b[p+off:p+s].split(b'\0')[0].decode())
 p+=s
assert versions==[(2,0x120400,0x120400)],versions
assert all(d.startswith(('/usr/lib/','/System/Library/')) for d in deps),deps
pl=plistlib.loads(Path(sys.argv[2]).read_bytes());pl.update(CFBundleIdentifier=pl['CFBundleIdentifier']+'.swift61',CFBundleDisplayName='SwiftUI 6.1 Test',MinimumOSVersion='18.4',CFBundleVersion='2',DTSDKName='iphoneos18.4',DTPlatformName='iphoneos',DTPlatformVersion='18.4')
Path(sys.argv[3]).write_bytes(plistlib.dumps(pl));print('PASS: iPhoneOS, min=18.4, SDK=18.4; system-only dependencies')
PY
python3 "$root/scripts/ipa_tool.py" create "$app" --output "$out/HelloSwiftUI-Swift61-iOS184-unsigned.ipa"
python3 "$root/scripts/ipa_tool.py" validate "$out/HelloSwiftUI-Swift61-iOS184-unsigned.ipa" --output "$out/validation"
sha256sum "$out/HelloSwiftUI-Swift61-iOS184-unsigned.ipa" > "$out/SHA256SUMS.txt"
