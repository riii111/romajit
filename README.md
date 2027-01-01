# Romajit

**Switch languages. Keep typing.**

日本語もEnglishもそのまま打てる。
Appleシリコン搭載Mac向けのIMEです。

`KtordeAPIwojissousuru` → **KtorでAPIを実装する**

変換はすべてローカル。
入力の学習・履歴保存・外部送信は行いません。

伏せ字の欄でも候補が見えることがあるため、**パスワードは自動入力かABCで**。

## Features

- **入力途中も日本語で読める**\
  `nyuuryoku` と打つと、`入` → `入r` → `入ry` → `入りょ` → `入りょk` → `入力`。
- **末尾の記号だけを変換**\
  未確定の `今日は、` で Ctrl + ; を押すと `今日は,` に変わります。
  Ctrl + J で `今日は、` に戻ります。
- **数式もそのまま入力**\
  `a` のあとに Space を押して `ア` と出ても、`/` を打つと `a /` に戻り、そのまま `a / b` と続けられます。
- **日本語は1音ずつ、英語は1文字ずつ削除**\
  Backspace を押すたびに `harnexusの削除` → `harnexusのさく` → `harnexusのさ` → `harnexusの` → `harnexus` → `harnexu`。

## 使ってみる

ビルドには[指定バージョンの.NET SDK](global.json)が必要です。

```sh
git clone https://github.com/riii111/romajit.git
cd romajit
./build.sh
```

1. 最後に表示される `Romajit.app` を `~/Library/Input Methods/` にコピーする。
2. 「システム設定」→「キーボード」→「テキスト入力」→「編集…」→「＋」から「日本語」の Romajit を追加する。
3. 入力メニューで **R** を選び、`kanji` → Space → Enter で「漢字」を確定する。

[キー操作・注意点・元に戻す方法](docs/usage.md)

[GPL-3.0-or-later](LICENSE) · [MeltypeOffline](https://github.com/riii111/Meltype/tree/855cd444e4a93e0c8ef120ead654b99af3cad053/mac/Offline) から派生し、2027年1月1日にアプリ構成と入力処理を変更しました。
