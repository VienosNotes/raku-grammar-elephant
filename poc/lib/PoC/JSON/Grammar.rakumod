#| RFC 8259 に沿った厳密な JSON Grammar（Phase 1）。
#|
#| 回復機構の検証対象として、寛容化のための特別な規則分割はしない。
#| 規則名は RFC 8259 の ABNF の生成規則名に合わせ、構造文字
#| （{ } [ ] : ,）はリテラルとして規則の中に書く。
#| Phase 1 の完了後はこのファイルを固定し、変更しない。
unit grammar PoC::JSON::Grammar;

# JSON-text = ws value ws
token TOP { <.ws> <value> <.ws> }

# ws = *( %x20 / %x09 / %x0A / %x0D )
# 組み込みの ws（\s を許す）を置き換え、RFC が許す 4 文字だけにする。
# Raku は CR LF を 1 書記素として扱い、<[\x20\x09\x0A\x0D]> はそれに一致しない。
# そのため CR LF を明示的な選択肢として加える。
token ws { [ <[\x20\x09\x0A\x0D]> | "\r\n" ]* }

# value = false / null / true / object / array / number / string
# 先頭の文字で候補が一意に決まるため、| による LTM の選択で書く。
token value {
    | <false> | <null> | <true>
    | <object> | <array>
    | <number> | <string>
}

token false { 'false' }
token null  { 'null' }
token true  { 'true' }

# object = begin-object [ member *( value-separator member ) ] end-object
token object {
    '{' <.ws>
    [ <member>+ % [ <.ws> ',' <.ws> ] <.ws> ]?
    '}'
}

# member = string name-separator value
token member { <string> <.ws> ':' <.ws> <value> }

# array = begin-array [ value *( value-separator value ) ] end-array
token array {
    '[' <.ws>
    [ <value>+ % [ <.ws> ',' <.ws> ] <.ws> ]?
    ']'
}

# number = [ minus ] int [ frac ] [ exp ]
# \d は Unicode の数字全般に一致するため、明示的に 0..9 を使う。
token number {
    '-'?
    [ '0' | <[1..9]> <[0..9]>* ]
    [ '.' <[0..9]>+ ]?
    [ <[eE]> <[+-]>? <[0..9]>+ ]?
}

# string = quotation-mark *char quotation-mark
# unescaped = %x20-21 / %x23-5B / %x5D-10FFFF
# CR LF の書記素は <-[... \x00..\x1F]> を通り抜けるため、先読みで除外する。
# （\n を文字クラスに加えると U+2028 なども除外されてしまうため使わない）
token string {
    '"'
    [ <!before "\r\n"> <-["\\\x00..\x1F]> | '\\' <escape> ]*
    '"'
}

# escape = " / \ / / / b / f / n / r / t / uXXXX
token escape {
    | <["\\/bfnrt]>
    | 'u' <[0..9a..fA..F]> ** 4
}
