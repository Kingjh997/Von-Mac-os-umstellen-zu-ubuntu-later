# SwiftUI unter Ubuntu

Der neue Workflow [Ubuntu SwiftUI IPA test (26.04)](../.github/workflows/ubuntu-swiftui-ipa.yml) verwendet den bereits im Repository verwendeten Linux-Cross-Compiler (Swift 5.8) und das iPhoneOS 16.5 SDK. Er typprüft und kompiliert echten `import SwiftUI`-Code, prüft die tatsächliche ARM64-iPhoneOS-Plattform und SwiftUI-Verknüpfung im Mach-O und erstellt eine IPA. Keine UIKit-Nachbildung, kein Xcode-Runner. Falls das ältere Swift-Programm eine nicht mehr bereitgestellte Linux-Laufzeitbibliothek braucht, läuft es in einem Ubuntu-22.04-Container auf dem Ubuntu-26.04-Runner.

- Unter **Actions** den neuen Workflow auswählen und starten.
- Bei Erfolg **HelloSwiftUI-Ubuntu-IPA** herunterladen und entpacken.
- **HelloSwiftUI-Ubuntu-unsigned.ipa** mit dem eigenen gültigen Zertifikat und Profil signieren (z. B. ESign/EJH).
- Auf dem iPhone öffnen und die Funktionen Tap +1 und Reset prüfen. Der Build allein bestätigt nicht die Gerätelaufzeit.

## Neuere Xcode-Projekte: xtool

[ubuntu-ios-toolchain](https://github.com/VeloxityNL/ubuntu-ios-toolchain) nutzt [xtool](https://github.com/xtool-org/xtool), SwiftPM und einen aus einem eigenen Xcode-XIP erzeugten Darwin-SDK. Das ist der nächste Integrationspfad für neuere SwiftUI-APIs und Xcode-Projekte. Der hier eingerichtete Test kopiert Xcode nicht; der direkte Swift-Compiler reicht für dieses kleine Projekt.

Das externe Projekt benötigt für den modernen Weg einen separat und autorisiert von Apple heruntergeladenen Xcode-XIP und ist laut seinem Installer für Ubuntu 24.04 x86_64 ausgelegt. Es wird nicht automatisch in einem öffentlichen GitHub-Runner installiert, da der XIP weder vorliegt noch in dieses öffentliche Repository gehört.

Auf einem entsprechend eingerichteten privaten Linux-Rechner kann nach Installation und SDK-Import mit dem externen Projekt ein eigenes Xcode-Projekt konvertiert werden:

```bash
ubuntu-ios doctor
ubuntu-ios convert MyApp.xcodeproj --target MyApp --out converted --bundle-id com.example.myapp
cd converted
ubuntu-ios build
```

Dieser moderne Weg ist in unserem Repository noch nicht getestet. Asset-Kataloge, Storyboards, Plugins, Makros und Erweiterungen müssen projektweise geprüft werden. Keine Apple-ID, XIP-Datei, Zertifikate, Schlüssel oder Profile in das öffentliche Repository hochladen.
