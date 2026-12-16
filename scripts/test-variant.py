"""Apply only inside package-ipa's disposable git archive."""
from pathlib import Path
import plistlib
import re
import sys

revision = sys.argv[1]
if Path(".git").exists() or not re.fullmatch("[0-9a-f]{40}", revision):
    sys.exit("Expected a disposable source export and full commit")
platform = Path("PadDock/App/Platform.swift")
control = Path("PadDock/App/PadDock.swift")
for path, keys in [(platform, ["https", "dashboard", "server.identity.v1", "fixture."]),
                   (control, ["database", "ssh"])]:
    source = path.read_text()
    for key in keys:
        original = '"HomePad.' + key + '"'
        if source.count(original) != 1:
            sys.exit("Review Keychain services before building")
        source = source.replace(original, '"HomePad.Test.' + key + '"')
    if path == control:
        source = source.replace(' · PadDock " + (Bundle.main.infoDictionary?["CFBundleShortVersionString"]',
                                ' · PadDock Test build " + (Bundle.main.infoDictionary?["CFBundleVersion"]')
    path.write_text(source)
info = Path("PadDock/Info.plist")
meta = plistlib.loads(info.read_bytes())
meta.update(CFBundleDisplayName="PadDock Test", HomePadTestRevision=revision)
info.write_bytes(plistlib.dumps(meta))
server = Path("PadDock/Core/Server.swift")
source = server.read_text()
marker = '            status["metrics"] = metrics'
if source.count(marker) != 1:
    sys.exit("Review status schema")
server.write_text(source.replace(marker, '''            let reading = ProcessReading.read()
            status["footprintBytes"] = reading.footprint
            status["processRun"] = Self.testRun
            status["revision"] = Bundle.main.object(forInfoDictionaryKey: "HomePadTestRevision")
            status["build"] = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion")
''' + marker).replace('    private var requests = 0', '''    private static let testRun = UUID().uuidString
    private var requests = 0'''))

project = Path("PadDock.xcodeproj/project.pbxproj")
text = project.read_text()
if text.count("PRODUCT_BUNDLE_IDENTIFIER = org.homepad.localserver;") != 2:
    sys.exit("Unexpected Xcode target")
project.write_text(text.replace("PRODUCT_BUNDLE_IDENTIFIER = org.homepad.localserver;",
                                "PRODUCT_BUNDLE_IDENTIFIER = org.homepad.isolatedtest.a17c9b;")
                   .replace("CURRENT_PROJECT_VERSION = 1;", "CURRENT_PROJECT_VERSION = 101;"))
