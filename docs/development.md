# 開発

Swift の整形には [Swift 公式ツールチェーン](https://www.swift.org/install/macos/) 6.2.4 付属の `swift-format` と [SwiftFormat](https://github.com/swiftformat/SwiftFormat/releases/tag/0.62.1) 0.62.1 を使います。
`swiftformat` が PATH にある状態で、次のコマンドを実行します。

```sh
./scripts/format-swift.sh
```

CI と同じ検査を、ファイルを書き換えずに実行するには `./scripts/format-swift.sh --lint` を使います。
`xcrun` が別の版を選ぶ場合は、`SWIFT_FORMAT` に Swift 6.2.4 の `swift-format` のパスを指定します。

関数の本文を複数行に整え、関数宣言の間に空行を入れます。空の関数 `{}` の直後は、SwiftFormat の規則では空行を補いません。
