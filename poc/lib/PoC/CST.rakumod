#| Match の木を、位置情報付きの CST（具象構文木）に変換する。
#|
#| 特定の Grammar に依存しない。名前付き・位置キャプチャをたどり、
#| 各ノードに規則名と半開区間 [from, to) を持たせる。キャプチャしない
#| 呼び出し（<.ws> など）とリテラルはノードにならないが、位置から復元できる。
#|
#| 位置の単位は Raku の Str と同じ書記素（grapheme）である。
#| コードポイントや UTF-16 の位置とは一致しない場合がある（README 参照）。
unit module PoC::CST;

use JSON::Fast;

#| CST の 1 ノード。children が空のノードは葉で、text を持つ。
class Node is export {
    has Str $.name is required;
    has Int $.from is required;
    has Int $.to   is required;
    has Str $.text is required;
    has Node @.children;

    method is-leaf(--> Bool) { !@!children }

    method to-data(--> Hash) {
        my %h = name => $!name, from => $!from, to => $!to;
        if self.is-leaf { %h<text> = $!text }
        else            { %h<children> = [ @!children.map(*.to-data) ] }
        %h
    }
}

#| Match から CST を作る。根の名前は $name（既定は TOP）。
sub cst(Match $m, Str :$name = 'TOP' --> Node) is export {
    my @children = $m.caps
        .sort({ .value.from, .value.to })
        .map({ cst(.value, name => ~.key) });
    Node.new(:$name, from => $m.from, to => $m.to, text => ~$m, :@children)
}

#| 木の形で表示する。例：
#|   object [0, 8)
#|   └── member [1, 7)
sub render-tree(Node $n --> Str) is export {
    my @lines;
    sub walk(Node $node, Str $prefix, Str $branch, Str $cont) {
        my $label = "$node.name() [$node.from(), $node.to())";
        $label ~= ' ' ~ $node.text.raku if $node.is-leaf;
        @lines.push: $prefix ~ $branch ~ $label;
        my @c = $node.children;
        for @c.kv -> $i, $child {
            my $last = $i == @c.end;
            walk($child, $prefix ~ $cont,
                 $last ?? '└── ' !! '├── ',
                 $last ?? '    ' !! '│   ');
        }
    }
    walk($n, '', '', '');
    @lines.join("\n")
}

#| JSON で表示する。機械的な比較（Phase 3・4 の厳密解析との照合など）に使う。
sub render-json(Node $n, Bool :$pretty = True --> Str) is export {
    to-json($n.to-data, :$pretty, :sorted-keys)
}
