#!/bin/sh
# Repository sanity checks that need no network, no Discourse and no gems.
set -eu

fail() { printf 'FAIL: %s\n' "$1" >&2; exit 1; }

[ -f README.md ] || fail "README.md missing"
[ -f LICENSE ] || fail "LICENSE missing"
[ -f CHANGELOG.md ] || fail "CHANGELOG.md missing"

# Shell scripts: dash-compatible syntax, shellcheck when available.
for f in $(git ls-files '*.sh'); do
    if command -v shellcheck >/dev/null 2>&1; then
        shellcheck -s dash -S warning "$f" || fail "shellcheck: $f"
    fi
    sh -n "$f" || fail "sh -n: $f"
done

# Ruby files: syntax check.
if command -v ruby >/dev/null 2>&1; then
    for f in $(git ls-files '*.rb'); do
        ruby -c "$f" >/dev/null || fail "ruby -c: $f"
    done
fi

# JSON files: must parse.
for f in $(git ls-files '*.json'); do
    python3 -c 'import json,sys; json.load(open(sys.argv[1]))' "$f" \
        || fail "invalid json: $f"
done

# If plugin.rb exists, it must declare the plugin metadata fields Discourse needs.
if [ -f plugin.rb ]; then
    for key in '# name:' '# about:' '# version:' '# authors:' '# url:'; do
        grep -q "^$key" plugin.rb || fail "plugin.rb missing metadata line: $key"
    done
fi

# Pure-Ruby unit tests (no Rails required).
if [ -f tests/code_test.rb ]; then
    if command -v ruby >/dev/null 2>&1; then
        ruby tests/code_test.rb || fail "ruby tests/code_test.rb"
    else
        echo "ruby not installed; skipped tests/code_test.rb"
    fi
fi

echo "repository checks ok"
