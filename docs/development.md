# 開発

## 入力の自動テスト

`./build.sh` の自己テストは手元のソースが対象です。
次のテストは macOS で現在動作している Romajit を使います。
確認したい版をインストールして反映させ、入力ソースに Romajit を選んでから実行します。

```sh
./scripts/test-installed-ime.sh
```

専用の入力欄が短時間だけ前面に出ます。手動の入力は不要です。
テストはこの欄だけにキーを送り、最初に `a` が「あ」になることを確認してから、未確定の文字列と範囲、Enter 後の確定結果を検査します。
途中で入力先や入力ソースが変わると停止します。利用者辞書の登録語によっては変換結果が異なります。

## Swift の整形

Swift の整形には [Swift 公式ツールチェーン](https://www.swift.org/install/macos/) 6.2.4 付属の `swift-format` と [SwiftFormat](https://github.com/swiftformat/SwiftFormat/releases/tag/0.62.1) 0.62.1 を使います。
`swiftformat` が PATH にある状態で、次のコマンドを実行します。

```sh
./scripts/format-swift.sh
```

CI と同じ検査を、ファイルを書き換えずに実行するには `./scripts/format-swift.sh --lint` を使います。
`xcrun` が別の版を選ぶ場合は、`SWIFT_FORMAT` に Swift 6.2.4 の `swift-format` のパスを指定します。

関数の本文を複数行に整え、関数宣言の間に空行を入れます。空の関数 `{}` の直後は、SwiftFormat の規則では空行を補いません。
