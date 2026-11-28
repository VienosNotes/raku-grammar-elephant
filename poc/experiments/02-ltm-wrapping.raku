#!/usr/bin/env raku
# §6.1 検証 #3・#4：
#   規則のラップの仕方によって LTM（最長トークンマッチング）が保たれるか。
#   - 通常の method でラップ → NFA が失われ、LTM が壊れる（不成立）
#   - Regex を clone して .wrap → Regex のままなので LTM が保たれる（成立）
use Test;

grammar G {
    token TOP { [ <short> | <long> ] .* }
    token short { 'ab' }
    token long  { 'abcd' }
}

sub derive(Str $how) {
    my $sub := Metamodel::GrammarHOW.new_type(name => "G-$how");
    $sub.^add_parent(G);
    for G.^methods(:local).grep(Regex) -> $m {
        next if $m.name eq 'TOP';
        if $how eq 'method' {
            $sub.^add_method($m.name, method (|c) { $m(self, |c) });
        }
        else {
            my $c = $m.clone;
            $c.wrap(method (|) { callsame });
            $sub.^add_method($m.name, $c);
        }
    }
    $sub.^compose;
    $sub
}

ok G.parse('abcdX')<long>:exists, 'original: LTM picks <long>';

# 不成立であることを確認する検証。LTM が直った場合（Rakudo の変更など）はここが失敗する。
ok derive('method').parse('abcdX')<short>:exists,
    'plain method wrapper: LTM is broken and <short> is picked';

ok derive('clone-wrap').parse('abcdX')<long>:exists,
    'clone + wrap: LTM still picks <long>';

ok G.parse('abcdX')<long>:exists, 'original grammar is unaffected';

done-testing;
