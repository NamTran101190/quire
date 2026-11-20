#!/bin/zsh
# Build and test TutorCore with swiftc directly. With Xcode installed, use
# `swift test` or Xcode instead. This script works around a broken Command Line
# Tools install: a stale usr/include/swift/module.modulemap (2023) redefines
# SwiftBridging, so every compile fails. A VFS overlay hides that file.
# Permanent fix: sudo rm /Library/Developer/CommandLineTools/usr/include/swift/module.modulemap
set -euo pipefail
cd "${0:A:h}/../Packages/TutorCore"
out=$(mktemp -d)
fw=/Library/Developer/CommandLineTools/Library/Developer/Frameworks
stale=/Library/Developer/CommandLineTools/usr/include/swift/module.modulemap
vfs=()
if [[ -f $stale ]]; then
  : > "$out/empty.modulemap"
  print "{\"version\":0,\"roots\":[{\"type\":\"file\",\"name\":\"$stale\",\"external-contents\":\"$out/empty.modulemap\"}]}" > "$out/vfs.yaml"
  vfs=(-vfsoverlay "$out/vfs.yaml" -Xcc -ivfsoverlay -Xcc "$out/vfs.yaml")
fi
swiftc $vfs -swift-version 6 -parse-as-library -enable-testing -module-name TutorCore \
  -emit-library -emit-module -emit-module-path "$out/TutorCore.swiftmodule" \
  -o "$out/libTutorCore.dylib" -Xlinker -install_name -Xlinker @rpath/libTutorCore.dylib \
  Sources/TutorCore/*.swift
print 'import Testing\n@main struct Runner { static func main() async { await Testing.__swiftPMEntryPoint() as Never } }' > "$out/main.swift"
swiftc $vfs -swift-version 6 -parse-as-library -I "$out" -L "$out" -lTutorCore \
  -F "$fw" -framework Testing -Xfrontend -disable-cross-import-overlays -plugin-path /Library/Developer/CommandLineTools/usr/lib/swift/host/plugins/testing -Xlinker -rpath -Xlinker "$fw" -Xlinker -rpath -Xlinker "$out" \
  -o "$out/tests" Tests/TutorCoreTests/*.swift "$out/main.swift"
"$out/tests"
