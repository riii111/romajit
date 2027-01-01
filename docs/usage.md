# Romajit の使い方

## キー操作

未確定の文字に対して使えます。確定後の再変換には対応していません。

| キー | 動作 |
| --- | --- |
| Enter / Esc | 表示どおりに確定 / 候補選択や入力を取り消す |
| Space / Shift + Space | 次候補 / 前候補。末尾が英語なら空白を入力 |
| ↓ / ↑ | 候補一覧を開く。選択中は次候補 / 前候補 |
| ← / → | 英単語を飛ばして前後の文節へ移動 |
| Backspace | 日本語は1音消して読みに戻す。英語は1文字消す |
| Ctrl + J / F6 | ひらがな |
| Ctrl + K / F7 | カタカナ |
| Shift + F8 | 半角カタカナ |
| Ctrl + L / F9 | 全角ローマ字 |
| Ctrl + ;、Ctrl + :、F8、F10 | 入力した半角ローマ字 |
| Ctrl + N / Ctrl + P | 次候補 / 前候補 |
| Ctrl + B / Ctrl + F | 前の文節 / 次の文節 |
| Ctrl + V / Ctrl + R、Page Down / Page Up | 7件先 / 7件前 |
| Ctrl + H / Ctrl + Delete（後退キー） | Backspace / Esc と同じ操作 |

「削除」を1音消すと「さく」に戻ります。Space で再変換でき、文字を打ち足すと自動判定が再開します。
英字のまま残したい語は [propernouns.txt](../Resources/propernouns.txt) に1行1語で追加して再ビルドします。

## 記号の変換

単独の `/` は「・」になります。
Space で末尾の記号の候補を送り、Shift + Space で戻します。
Enter で確定し、Esc で候補選択を取り消します。

| キー | 表示順 |
| --- | --- |
| `/` | ・ → ／ → / |
| `.` | 。 → ． → . |
| `,` | 、 → ， → , |
| `[` | 「 → 【 → [ → ［ → 『 |
| `]` | 」 → 】 → ] → ］ → 』 |

英語やコードでは半角を維持します。
`/tmp` のようにパスと分かると、最初の「・」も半角に戻ります。
Markdown 用に `-`、`+`、`*`、`#`、`>`、`|`、バッククォートの直後は Space で空白を入れます。
これらの記号は単独で打ち、↓ で候補を開いてから Space で選べます。

## 入力時の注意

- **送信**　記号直後は原則として Enter を離すまで確定を待ちます。押下状態を取得できないときの長押しや、数字・空白で既に確定したあとの Enter は送信になることがあります。
- **機密入力**　端末の非表示入力や CSS の伏せ字欄では未確定文字が見える場合があります。Chrome で機密入力に切り替わると先頭が欠けることもあります。手入力は欄に移る前に ABC へ切り替えてください。
- **入力先の変更**　確定中に入力先の変更や機密入力への移行を検知した場合、その打鍵をアプリに渡しません。欄を移る前に確定してください。
- **記号**　`[kanji]` は「感じ」をかぎ括弧で囲み、`array[0]` は半角のままです。
- **ターミナル**　Rex、Terminal、iTerm2、WezTerm、Alacritty、Ghostty、kitty、Warp は原則英数です。カーソル直前の最大256 UTF-16単位を読み、コメントや引用符内、会話プロンプトでは変換します。Neovim のモードやペインは監視しません。

## 更新と取り外し

一覧に出ないときはログインし直してください。更新時は ABC に切り替え、旧版を別の場所に保管してから新版を配置し、ログインし直します。
元に戻すには以前の入力ソースを選び、設定から Romajit を外し、`Romajit.app` を `~/Library/Input Methods/` の外へ移してログインし直します。

## ビルドと出典

初回ビルドは GitHub と NuGet から依存関係を取得し、アドホック署名を検査して自己テストを実行します。Developer ID 署名・公証はありません。

[Meltype](https://github.com/meltype/Meltype/tree/4ddbcdcc5df213b8e3fbf378ecab013d301697f6) のエンジンと行判定は無改変で、[ビルド設定](../Directory.Build.targets) から内部 API を参照します。
辞書は Meltype と [Mozc](https://github.com/google/mozc/tree/a069a88d4cb5c011de0f9aebb6c149a1c808d904/src/data) のデータから生成します。
[辞書のライセンス](https://github.com/meltype/Meltype/blob/4ddbcdcc5df213b8e3fbf378ecab013d301697f6/THIRD-PARTY-NOTICES.md) と .NET の通知はアプリの `Contents/Resources/Licenses` に同梱します。
