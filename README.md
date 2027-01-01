# Romajit

**Switch languages. Keep typing.**

日本語もEnglishも、そのまま打てる。Apple Silicon Mac 向けの日英混在入力メソッド。

| 打鍵 | 表示 |
| --- | --- |
| `kyouhaharnexustosabiql` | 今日はharnexusとsabiql |
| `KtordeAPIwojissousuru` | KtorでAPIを実装する |
| `[kanji]` | 「感じ」 |
| `array[0]` | array[0] |

入力を続ける間は元のローマ字で判定し直す。たとえば `nyuuryoku` の途中は「入」「入r」「入ry」「入りょ」「入りょk」「入力」と変わる。
Enter で表示中の文字を確定する。意図しない変換は確定前に Space で直せる。

## 使う前に

**パスワードやトークンには自動入力を使う。手入力する場合は欄に移る前に ABC に切り替える。**

- 選択中は打鍵が IME に届く。Secure Event Input や認証アプリを検出したら変換を止める。追加の権限は要求しない。
- ターミナルの非表示入力や CSS で伏せた通常欄では、候補や未確定文字が見えることがある。Chrome で入力途中に機密入力へ切り替わると、先頭の文字が失われる場合もある。確定中に入力先の変更や機密入力への移行を検知すると、別の欄への誤入力を防ぐため、そのときの文字や Tab などを入力先に渡さない。入力欄を移る前に確定する。
- 変換はローカルで行う。入力の学習、履歴の保存、外部送信の機能は組み込んでいない。OS の診断情報、プロセスメモリ、入力先アプリには文字が残り得る。
- 数字と空白などで既に確定しているときは、最初の Enter が送信になることがある。送信前に未確定表示を確認する。

## ビルドと導入

macOS 14 以降の Apple Silicon、Swift 6.1 以降の Xcode または Command Line Tools、Git、.NET SDK 11.0.101 を使う。

```sh
git clone https://github.com/riii111/romajit.git
cd romajit
./build.sh
```

初回は GitHub から固定したソースと辞書データを、NuGet からビルド用パッケージを取得する。
アドホック署名の検査と自己テストに成功すると、最後に新しい `.build/run.*/Romajit.app` のパスを表示する。
ビルドだけでは入力ソースに追加されない。Developer ID 署名と公証は行っていない。

1. Finder で「移動」→「フォルダへ移動…」から `~/Library/Input Methods/` を開き、生成した Romajit.app をコピーする。
2. 「システム設定」→「キーボード」→「テキスト入力」の「編集…」で「＋」から日本語の Romajit を追加する。表示されない場合はいったんログアウトしてログインする。
3. 入力メニューで **R** の Romajit を選び、テキストエディットで `kanji` → Space → Enter を試す。「漢字」が確定すれば準備完了。

更新時は ABC に切り替え、前のアプリを入力メソッド用フォルダの外に保管してから新版を配置し、ログインし直す。
元に戻すときは以前の入力ソースを選び、設定から Romajit を外し、Romajit.app をフォルダの外へ移してログインし直す。MeltypeOffline と併用できる。

## 操作

| キー | 未確定文字があるときの動作 |
| --- | --- |
| Space / Shift + Space | 次候補 / 前候補。「売った」は Space で「打った」になる。末尾が英語なら空白を入力する |
| ↓ / ↑ | 一覧を開く。選択中は次候補 / 前候補 |
| ← / → | 選択中の文節を移動する。英単語は飛ばす |
| Enter | 表示中の全体を確定する |
| Esc | 選択をやめる。選択中でなければ未確定入力を取り消す |
| Backspace | 日本語は1音消して読みへ戻す。「削除」なら「さく」。英語は1文字消す |
| Ctrl + J / F6 | ひらがな |
| Ctrl + K / F7 | カタカナ |
| Shift + F8 | 半角カタカナ |
| Ctrl + L / F9 | 全角ローマ字 |
| Ctrl + ;、Ctrl + :、F8、F10 | 入力した半角ローマ字 |
| Ctrl + N / P | 次候補 / 前候補 |
| Ctrl + B / F | 選択中に前の文節 / 次の文節 |
| Ctrl + V / R、Page Down / Up | 選択中に7件先 / 7件前 |
| Ctrl + H / Ctrl + Delete（後退キー） | Backspace / Esc と同じ操作 |

表記の切り替えは未確定の語全体に適用する。選択中なら一覧を閉じる。ファンクションキーには Fn が必要な場合がある。
削除後は Space で残った読みを変換できる。文字を打ち足すと自動判定が再開する。
一覧はキーボード操作専用。確定後の再変換には対応していない。
綴りを維持したい技術語は [propernouns.txt](Resources/propernouns.txt) に1行1語で追加して再ビルドする。

### 記号・Markdown

単独または日本語に続く `, . [ ] ! ? ( ) ~ : ;` は `、 。 「 」 ！ ？ （ ） 〜 ： ；` になる。
英語に続く記号、小数点、`!=`、`~/`、Markdown の `- [ ]`、`[感じ](url)`、バッククォート内は半角を保つ。
バッククォート内でも数字の直後に空白を入れるとコード判定が切れる。改行をまたぐコードブロックや複雑な入れ子には ABC を使う。

記号直後に Enter を押し続けても送信しにくいように、キーを離すまで確定を待つ。
押下状態や未確定範囲を取得できなければすぐに確定する。長押しでの送信を完全には防げない。

### ターミナル

Rex、Terminal、iTerm2、WezTerm、Alacritty、Ghostty、kitty、Warp では通常は英数を直接入力する。
未確定文字がないときにカーソル直前の最大256 UTF-16単位を読み、現在行がコメント、引用符内、会話プロンプト（`› ` など）と判定できれば変換する。
行を取得できないときは英数になる。シェル内でも判定は変わるので、正確に打ちたいコマンドには ABC を使う。
Neovim のモードやペインは監視しない。

## ソースとライセンス

[GPL-3.0-or-later](LICENSE)。[MeltypeOffline](https://github.com/riii111/Meltype/tree/855cd444e4a93e0c8ef120ead654b99af3cad053/mac/Offline) から派生し、2027年1月1日に独立した macOS アプリとして構成とビルドを変更した。

- [Meltype](https://github.com/meltype/Meltype/tree/4ddbcdcc5df213b8e3fbf378ecab013d301697f6) のエンジン、行の判定、辞書を使用する。ソースは変更せず、[ビルド設定](Directory.Build.targets) で C# の接続部分から内部 API を参照する。
- [Mozc](https://github.com/google/mozc/tree/a069a88d4cb5c011de0f9aebb6c149a1c808d904/src/data) は辞書生成にデータだけを使う。辞書には個別のライセンスがある。[上流の第三者通知](https://github.com/meltype/Meltype/blob/4ddbcdcc5df213b8e3fbf378ecab013d301697f6/THIRD-PARTY-NOTICES.md) と Mozc、.NET NativeAOT の通知はアプリの `Contents/Resources/Licenses` に格納する。
