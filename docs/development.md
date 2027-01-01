# 開発

Swift の整形には Xcode 26.3 付属の `swift-format` 6.2.4 と [SwiftFormat](https://github.com/swiftformat/SwiftFormat/releases/tag/0.62.1) 0.62.1 を使います。
`swiftformat` が PATH にある状態で、次のコマンドを実行します。

```sh
./scripts/format-swift.sh
```

CI と同じ検査を、ファイルを書き換えずに実行するには `./scripts/format-swift.sh --lint` を使います。
Xcode が既定でない場合は、`DEVELOPER_DIR=/Applications/Xcode_26.3.app/Contents/Developer` を指定します。

関数の本文を複数行に整え、関数宣言の間に空行を入れます。空の関数 `{}` の直後は、SwiftFormat の規則では空行を補いません。
