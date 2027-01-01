#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

swift_format=${SWIFT_FORMAT:-$(xcrun --find swift-format)}
[[ $("$swift_format" --version) == 6.2.4 ]] || { echo 'swift-format 6.2.4 is required' >&2; exit 1; }
[[ $(swiftformat --version) == 0.62.1 ]] || { echo 'SwiftFormat 0.62.1 is required' >&2; exit 1; }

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
