#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

if ! xcode_info=$(xcodebuild -version 2>&1); then
    echo "Xcode 26.3 is required (found: $xcode_info)" >&2
    exit 1
fi
xcode_version=${xcode_info%%$'\n'*}
[[ $xcode_version == 'Xcode 26.3' ]] || { echo "Xcode 26.3 is required (found: $xcode_version)" >&2; exit 1; }
swift_format=$(xcrun --find swift-format)
echo "swift-format: $("$swift_format" --version)"
swiftformat_version=$(swiftformat --version)
[[ $swiftformat_version == 0.62.1 ]] || { echo "SwiftFormat 0.62.1 is required (found: $swiftformat_version)" >&2; exit 1; }

case "${1:-}" in
    "")
        "$swift_format" format --in-place --recursive Sources Tests
        swiftformat Sources Tests --rules wrapFunctionBodies,blankLinesBetweenScopes --swift-version 6.0 --cache ignore
        ;;
    --lint)
        "$swift_format" lint --strict --recursive Sources Tests
        swiftformat Sources Tests --rules wrapFunctionBodies,blankLinesBetweenScopes --swift-version 6.0 --cache ignore --lint
        ;;
    *)
        echo "Usage: $0 [--lint]" >&2
        exit 2
        ;;
esac
