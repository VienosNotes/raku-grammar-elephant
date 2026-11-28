#| PoC::JSON::Grammar の Match から Raku の値を作る Actions。
#|
#| Phase 2 以降で「Actions の実行タイミング」や「回復結果に対する
#| Actions の再利用」を調べるための参照実装でもある。
#| 値の型は JSON::Fast の from-json に合わせる（テストで照合している）。
unit class PoC::JSON::Actions;

method TOP($/)    { make $<value>.made }
method value($/)  { make $/.values[0].made }
method false($/)  { make False }
method null($/)   { make Any }
method true($/)   { make True }
method object($/) { make %( $<member>.map(*.made) ) }
method member($/) { make $<string>.made => $<value>.made }
method array($/)  { make [ $<value>.map(*.made) ] }
method number($/) { make +~$/ }
method string($/) { make decode-string(~$/.substr(1, *-1)) }

my %simple = '"' => '"', '\\' => '\\', '/' => '/',
             b => "\b", f => "\f", n => "\n", r => "\r", t => "\t";

#| エスケープを展開する。\uXXXX のサロゲートペアは 1 文字に結合する。
#| 対にならないサロゲートは文法上は正しいが、Raku の文字列では表せないため
#| U+FFFD に置き換える。
sub decode-string(Str $s --> Str) {
    $s.subst(
        / '\\' [ 'u' $<hi>=[<xdigit> ** 4] [ '\\u' $<lo>=[<xdigit> ** 4] ]?
               | $<c>=. ] /,
        -> $m {
            if $m<c> {
                %simple{~$m<c>}
            }
            else {
                my $hi = :16(~$m<hi>);
                my $lo = $m<lo> ?? :16(~$m<lo>) !! Nil;
                if 0xD800 <= $hi <= 0xDBFF && $lo.defined && 0xDC00 <= $lo <= 0xDFFF {
                    chr(0x10000 + ($hi - 0xD800) * 0x400 + ($lo - 0xDC00))
                }
                else {
                    my $first = 0xD800 <= $hi <= 0xDFFF ?? "\x[FFFD]" !! chr($hi);
                    $first ~ ($lo.defined
                        ?? (0xD800 <= $lo <= 0xDFFF ?? "\x[FFFD]" !! chr($lo))
                        !! '')
                }
            }
        },
        :g
    )
}
