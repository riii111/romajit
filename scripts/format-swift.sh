#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

if [[ -n ${SWIFT_FORMAT:-} ]]; then
    swift_format=$SWIFT_FORMAT
elif [[ $(uname -s) == Darwin ]]; then
    swift_format=$(xcrun --find swift-format)
else
    swift_format=$(command -v swift-format)
fi
swift_format_version=$("$swift_format" --version)
[[ $swift_format_version == 6.2.4 ]] || { echo "swift-format 6.2.4 is required (found: $swift_format_version)" >&2; exit 1; }
echo "swift-format: $swift_format_version"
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
