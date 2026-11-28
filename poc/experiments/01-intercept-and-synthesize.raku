#!/usr/bin/env raku
# §6.1 検証 #1・#2・#4：
#   既存の Grammar を無改変のまま、サブクラスで規則に介入し、
#   失敗した規則の代わりに合成した Match（Elephant）を親へ返せるか。
#   ラップは clone + .wrap で行う（NFA を保ち LTM を壊さないため）。
use Test;

grammar J {
    token TOP { \s* <value> \s* }
    proto token value {*}
    token value:sym<num> { \d+ }
    token value:sym<str> { '"' <-["]>* '"' }
    token value:sym<obj> { '{' \s* [<pair>* % [\s* ',' \s*]] \s* '}' }
    token pair { <value:sym<str>> \s* ':' \s* <value> }
}

role Elephant { has $.rule }

my $sub := Metamodel::GrammarHOW.new_type(name => 'J-Elephant');
$sub.^add_parent(J);
my %plan = 6 => 3;    # 回復プラン：位置 6 で value を 3 文字免除する

for J.^methods(:local).grep(Regex) -> $m {
    my $name = $m.name;
    my $c = $m.clone;
    $c.wrap(method (|) {
        my $r = callsame;
        if $r.pos < 0 && $name eq 'value' && (%plan{self.pos}:exists) {
            # 内部 API：新しい Cursor を作り、指定位置で成功させる
            my $cur := self.'!cursor_start_cur'();
            $cur.'!cursor_pass'(self.pos + %plan{self.pos}, $name);
            return $cur but Elephant($name);
        }
        $r
    });
    $sub.^add_method($name, $c);
}
$sub.^compose;

my $broken = '{"x": ???, "y": 2}';
nok J.parse($broken), 'strict grammar rejects the broken input';

my $m = $sub.parse($broken);
ok $m, 'derived grammar recovers';
my @pairs = $m<value><pair>;
ok @pairs[0]<value> ~~ Elephant, 'first value is an Elephant';
is ~@pairs[0]<value>, '???', 'Elephant covers ???';
nok @pairs[1]<value> ~~ Elephant, 'second value is a normal match';
is ~@pairs[1]<value>, '2', 'second value is 2';

ok $sub.parse('{"x": 1, "y": "a"}'), 'derived grammar still accepts valid input';
ok J.parse('{"x": 1}'), 'original grammar is unaffected';

done-testing;
