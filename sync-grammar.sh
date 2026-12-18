#!/bin/sh
# Copies Geng's TextMate grammar, which code blocks are colored with, from the
# compiler's repository, where it lives and is checked against the parser's
# keywords (geng-lang tools/textmate/README.md).
#
#   ./sync-grammar.sh           copy it into syntaxes/
#   ./sync-grammar.sh --check   change nothing; fail if the copy is not current
#
# GENG_LANG names the checkout, ~/prj/geng-lang by default.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
from=${GENG_LANG:-$HOME/prj/geng-lang}/tools/textmate/geng.tmLanguage.json
to=$here/syntaxes/geng.tmLanguage.json
[ -f "$from" ] || { echo "sync-grammar.sh: no $from; set GENG_LANG to the geng-lang checkout" >&2; exit 2; }
if [ "${1:-}" = --check ]; then
    if cmp -s "$from" "$to"; then
        echo "sync-grammar.sh: syntaxes/geng.tmLanguage.json is current"
    else
        echo "sync-grammar.sh: syntaxes/geng.tmLanguage.json differs from $from; run ./sync-grammar.sh" >&2
        exit 1
    fi
else
    cp "$from" "$to"
    echo "sync-grammar.sh: copied $from"
fi
