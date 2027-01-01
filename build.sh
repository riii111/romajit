#!/bin/bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (C) 2027 Romajit contributors
set -euo pipefail
cd "$(dirname "$0")"

[[ "$(uname -sm)" == 'Darwin arm64' ]] || { echo "Requires Apple silicon macOS" >&2; exit 1; }
export DOTNET_CLI_TELEMETRY_OPTOUT=1 DOTNET_GENERATE_ASPNET_CERTIFICATE=false
export NUGET_PACKAGES="${NUGET_PACKAGES:-$HOME/.nuget/packages}"
export MACOSX_DEPLOYMENT_TARGET=14.0

mkdir -p .build
out=$(mktemp -d "$PWD/.build/run.XXXXXXXX")

# Keep separate, clean checkouts for each revision, including when building offline.
checkout() {
    local dir=$1 repo=$2 sha=$3
    shift 3
    [[ "$sha" =~ ^[a-f0-9]{40}$ ]]
    if [[ ! -d "$dir/.git" ]]; then
        git init -q "$dir"
        git -C "$dir" sparse-checkout set --no-cone "$@"
        git -C "$dir" fetch --no-tags --depth=1 "https://github.com/$repo.git" "$sha"
        git -C "$dir" checkout -q --detach "$sha"
    fi
    local changes
    changes=$(git -C "$dir" status --porcelain --ignored)
    if [[ "$(git -C "$dir" rev-parse HEAD)" != "$sha" || -n "$changes" ]]; then
        echo "Invalid dependency checkout: $dir" >&2
        exit 1
    fi
    echo "$repo $sha"
}

pin=4ddbcdcc5df213b8e3fbf378ecab013d301697f6
engine="$PWD/.build/meltype-$pin"
checkout "$engine" meltype/Meltype "$pin" \
    /src/Meltype.Engine/ /src/Meltype.Core/Libraries/CodeText/CodeText.cs /dictionaries/ \
    /native/mozc/MOZC_COMMIT /native/mozc/MOZC-LICENSE.txt /native/mozc/MOZC-UT-NOTICE.txt /THIRD-PARTY-NOTICES.md
data=$(cat "$engine/native/mozc/MOZC_COMMIT")
mozc="$PWD/.build/mozc-$data"
checkout "$mozc" google/mozc "$data" /src/data/

app="$out/Romajit.app"
c="$app/Contents"
r="$c/Resources"
mkdir -p "$c/MacOS" "$c/Frameworks" "$r/Licenses"

opts=(-c Release "-p:MeltypeDir=$engine" --artifacts-path "$PWD/.build/artifacts")
if [[ -n "${FEED:-}" ]]; then opts+=("-p:RestoreSources=$FEED" -p:NuGetAudit=false); fi
dotnet build Bridge/Dictionary "${opts[@]}"
dotnet "$PWD/.build/artifacts/bin/Dictionary/release/Dictionary.dll" "$mozc/src/data" "$engine/dictionaries" "$r/meltype.dic"
dotnet publish Bridge/RomajitBridge.csproj "${opts[@]}" -r osx-arm64 -o "$PWD/.build/lib"
lib="$c/Frameworks/libRomajitBridge.dylib"
cp "$PWD/.build/lib/libRomajitBridge.dylib" "$lib"
install_name_tool -id @executable_path/../Frameworks/libRomajitBridge.dylib "$lib"

swiftc -O -import-objc-header Bridge/Engine.h Sources/*.swift Tests/*.swift \
    -L "$c/Frameworks" -lRomajitBridge -o "$c/MacOS/Romajit"
cp Resources/Info.plist "$c/"
cp Resources/icon.tiff Resources/propernouns.txt "$r/"
for lang in ja en; do
    mkdir "$r/$lang.lproj"
    cp Resources/InfoPlist.strings "$r/$lang.lproj/"
done
cp LICENSE "$engine/THIRD-PARTY-NOTICES.md" "$engine"/native/mozc/*.txt "$r/Licenses/"
runtime="$NUGET_PACKAGES/microsoft.netcore.app.runtime.nativeaot.osx-arm64/11.0.1"
cp "$runtime/LICENSE.TXT" "$r/Licenses/DOTNET-LICENSE.txt"
cp "$runtime/THIRD-PARTY-NOTICES.TXT" "$r/Licenses/DOTNET-NOTICES.txt"

codesign --force -s - "$lib"
codesign --force -s - "$app"
codesign --verify --deep --strict "$app"
"$c/MacOS/Romajit" --check | tee "$out/results"
grep -Fxq '今日はharnexus' "$out/results"
echo "$app"
