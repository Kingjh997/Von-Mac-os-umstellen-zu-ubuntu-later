# Swift 6.1 / iOS 18.4: separate experiment

The existing working Swift 5.8 / iOS 16.5 workflow is unchanged on main and backed up in `backup-swift58-ios165`. This branch is an unsigned counter-app experiment; it does not claim a successful build until tested.

## Requirements

- Ubuntu x86_64 with Swift 6.1.x (use an officially supported Linux distribution or container for that toolchain).
- Your own authorized Xcode 16.3 XIP from [Apple](https://developer.apple.com/services-account/download?path=/Developer_Tools/Xcode_16.3/Xcode_16.3.xip), which contains iOS SDK 18.4.
- [xtool 1.12.2](https://github.com/xtool-org/xtool/releases/tag/1.12.2), whose historical setup instructions explicitly target Swift 6.1 and Xcode 16.3.

Build the SDK on an authorized Linux machine using xtool's SDK-only command (no signing login needed for the unsigned probe):

```sh
xtool sdk build /path/to/Xcode_16.3.xip /private/path/ios-sdk
bash scripts/build_swiftui_61.sh /private/path/ios-sdk/darwin.artifactbundle
```

The test builds the same SwiftUI counter via SwiftPM, checks the ARM64 device executable, genuine SwiftUI linkage, SDK 18.4, and deployment compatibility with iOS 18.5, then packages an unsigned IPA. Output is `dist-swiftui-61/HelloSwiftUI-Swift61-iOS184-unsigned.ipa`. It uses a distinct bundle identifier so it needn't replace the old test app; sign it with an appropriate provisioning profile before testing.

This is not yet a hosted Actions workflow. The public repository must not contain the XIP, SDK, private keys or signing credentials. A permissible private SDK source or a private Linux runner with the SDK prepared locally is needed before the newer build can be run. Do not copy the SDK into public GitHub caches or artifacts. The old workflow and deployment target are unchanged.
