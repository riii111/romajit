# Romajit

**Switch languages. Keep typing.**

日本語もEnglishもそのまま打てる。
Appleシリコン搭載Mac向けのIMEです。

`KtordeAPIwojissousuru` → **KtorでAPIを実装する**

変換はすべてローカル。
入力の学習・履歴保存・外部送信は行いません。

伏せ字の欄でも候補が見えることがあるため、**パスワードは自動入力かABCで**。

## 使ってみる

macOS 14以降、Swift 6.1以降、Git、.NET SDK 11.0.101 が必要です。

```sh
git clone https://github.com/riii111/romajit.git
cd romajit
./build.sh
```

1. 最後に表示される `Romajit.app` を `~/Library/Input Methods/` にコピーします。
2. 「システム設定」→「キーボード」→「テキスト入力」→「編集…」→「＋」から「日本語」の Romajit を追加します。
3. 入力メニューで **R** を選び、`kanji` → Space → Enter で「漢字」を確定します。

[キー操作・注意点・元に戻す方法](docs/usage.md)

[GPL-3.0-or-later](LICENSE) · [MeltypeOffline](https://github.com/riii111/Meltype/tree/855cd444e4a93e0c8ef120ead654b99af3cad053/mac/Offline) から派生し、2027年1月1日にアプリ構成と入力処理を変更しました。
