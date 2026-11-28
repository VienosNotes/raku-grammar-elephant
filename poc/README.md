# Grammar::Elephant PoC

[docs/Grammar-Elephant.md](../docs/Grammar-Elephant.md) の §7 で計画した PoC の作業場所です。現在は Phase 1（厳密な JSON Grammar と CST を出力する CLI）が揃っています。

動作確認の環境：Rakudo Star 2026.11（MoarVM 2026.11）。

## 構成

```text
poc/
├── lib/PoC/JSON/Grammar.rakumod   厳密な JSON Grammar（RFC 8259）。Phase 1 完了後は固定する
├── lib/PoC/JSON/Actions.rakumod   Match から Raku の値を作る Actions（参照実装）
├── lib/PoC/CST.rakumod            Grammar に依存しない Match → CST 変換と表示
├── bin/json-cst                   CST を出力する CLI
├── t/                             Phase 1 のテスト
├── corpus/valid/                  正しい JSON のサンプル（Phase 4 の機械的な変異の元にする）
├── corpus/phase3-cases.json       Phase 3 の回復対象の入力と期待する回復（§7 の表）
└── experiments/                   §6.1 の予備検証（自己検証つきのスクリプト）
```

## 使い方

すべて `poc/` で実行します。

```bash
prove6 -l t
```

```bash
prove6 experiments/*.raku
```

```bash
echo '{"x": [1, true]}' | raku -Ilib bin/json-cst
```

```bash
raku -Ilib bin/json-cst --format=json corpus/valid/nested.json
```

`json-cst` は、不正な入力に対してエラーを表示し、終了コード 1 を返します。

`echo` が付ける末尾の改行は空白なので、`TOP` の区間だけが 1 長くなります。

```text
TOP [0, 17)
└── value [0, 16)
    └── object [0, 16)
        └── member [1, 15)
            ├── string [1, 4) "\"x\""
            └── value [6, 15)
                └── array [6, 15)
                    ├── value [7, 8)
                    │   └── number [7, 8) "1"
                    └── value [10, 14)
                        └── true [10, 14) "true"
```

## Grammar の方針

- 規則名は RFC 8259 の ABNF の生成規則名（`value`、`object`、`member`、`array`、`number`、`string` など）に合わせています。
- 構造文字（`{ } [ ] : ,`）はリテラルとして規則の中に書き、規則には分けていません。RFC には `begin-object` などの生成規則がありますが、これを規則にすると、規則単位の介入でもリテラルの欠落を回復できてしまいます。§6.2 で述べた制約が見えなくなるため、通常の手書きの Grammar に近い書き方を選んでいます。
- `value` は `|` による LTM の選択で書いています。比較対象の第三者製 Grammar として使う JSON::Tiny（Rakudo Star に同梱）は、proto 規則で書かれています。この 2 つで、LTM の 2 つの書き方の両方を検証できます。
- 正しさは、正しい入力について JSON::Fast の `from-json` と Actions の結果を照合して確認しています。

### Grammar の固定

Phase 1 の完了を確認したら、Grammar のソースを固定し、以降の Phase では変更しません。たとえば Git のタグで固定点を記録します。

```bash
git tag phase1-grammar-frozen
```

固定後の変更の有無は、次のコマンドで確認できます。

```bash
git diff --stat phase1-grammar-frozen -- poc/lib/PoC/JSON/Grammar.rakumod
```

## CST

`PoC::CST` は、Match の名前付きキャプチャ・位置キャプチャをたどって CST を作ります。特定の Grammar に依存しないので、JSON::Tiny など他の Grammar の Match にもそのまま使えます。

- 各ノードは規則名と半開区間 `[from, to)` を持ちます。子を持たない葉ノードはテキストも持ちます。
- `<.ws>` のようにキャプチャしない呼び出しや、リテラルはノードになりません。どちらも位置から復元できます。
- テストで次の不変条件を確認しています：text が入力の該当範囲と一致すること、子が親の区間に含まれること、子が位置順に並び互いに重ならないこと。

## 既知の制約：書記素（NFG）

Raku の `Str` は、文字列を書記素（grapheme）の列として扱います（NFG）。RFC 8259 はコードポイント単位で定義されているため、次の食い違いがあります。

- **位置の単位は書記素です。** CST の `from` / `to` は書記素単位のオフセットで、CR LF や「e + 結合アキュート」は 1 単位と数えます。コードポイントのオフセットや、エディタで使われがちな UTF-16 のオフセットとは一致しません。エディタと連携する段階で変換が必要です。
- **CR LF は 1 書記素です。** `<[\x0A\x0D]>` のような文字クラスは CR LF に一致しません。Grammar では、空白と文字列の内部で CR LF を明示的に扱っています。
- **結合文字が構文文字とまとまります。** 結合文字（U+0301 など）が `"` や `\` の直後にあると、両者が 1 書記素になり、構文文字として認識されません。そのため次の判定が RFC と食い違います。いずれも `todo` テストとして記録しています。
  - 結合文字で始まる文字列 `"́"`（エスケープではなく生の U+0301）を拒否してしまう
  - `\` の直後に結合文字があるとき、不正なエスケープとして拒否せずに受理してしまう
  - 閉じ引用符の直後に結合文字があるとき、文字列の終わりと認識せずに受理してしまう場合がある

結合文字が構文文字の直後に来る入力は、実用上まれです。そのため Phase 1 ではこれらの制約を受け入れ、Grammar を自然な書き方のまま保ちます。規則の中にコードによる判定を入れれば回避できますが、Grammar が不自然になり、回復の実験にも影響するため、ここでは採りません。

## 次の Phase に向けて

- Phase 2 では、まず §6.1 の clone + wrap の手法を `lib/` に切り出し、規則の開始・成功・失敗のトレースと、最遠失敗位置での呼び出し階層の取得に使います。
- Phase 3 の入力は `corpus/phase3-cases.json` から読み込めます。各ケースが厳密解析で拒否されること（`strict` のみ受理）は `t/02-invalid.rakutest` で確認しています。
- JSON::Tiny の Grammar は `use JSON::Tiny;` の後、`JSON::Tiny::Grammar` として使えます。
