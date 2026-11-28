#!/usr/bin/env bash
# Regression tests for the Nushell error classes covered by SKILL.md.
#
# Each case has three files in tests/cases/:
#   <case>.bad.nu    - the mistake; the runner must CATCH it (non-zero exit,
#                      or exit 0 with output differing from <case>.expected)
#   <case>.good.nu   - the fix; must exit 0 and match <case>.expected exactly
#   <case>.expected  - the correct output
#
# Usage: tests/run.sh          (or NU=/path/to/nu tests/run.sh)
set -u

HERE="$(cd "$(dirname "$0")" && pwd)"
NU="${NU:-/usr/bin/nu}"
CASES="$HERE/cases"

echo "Nu under test: $("$NU" --version 2>/dev/null || echo "$NU")"
echo

pass=0
fail=0

for good in "$CASES"/*.good.nu; do
    case_id="$(basename "$good" .good.nu)"
    bad="$CASES/$case_id.bad.nu"
    expected="$CASES/$case_id.expected"
    out_g="$HERE/.out.$case_id.good"
    err_g="$HERE/.err.$case_id.good"
    out_b="$HERE/.out.$case_id.bad"
    err_b="$HERE/.err.$case_id.bad"
    ok=1

    echo "== $case_id"

    # good variant: must exit 0 and reproduce expected output
    "$NU" "$good" >"$out_g" 2>"$err_g"
    code_g=$?
    if [ "$code_g" -ne 0 ]; then
        echo "   good: FAIL (exit $code_g, expected 0)"
        sed -n '1,4p' "$err_g" | sed 's/^/         /'
        ok=0
    elif ! diff -u "$expected" "$out_g" >/dev/null 2>&1; then
        echo "   good: FAIL (output differs from expected)"
        diff -u "$expected" "$out_g" | sed 's/^/         /'
        ok=0
    else
        echo "   good: OK (exit 0, output matches expected)"
    fi

    # bad variant: must be caught - non-zero exit, or wrong output
    "$NU" "$bad" >"$out_b" 2>"$err_b"
    code_b=$?
    if [ "$code_b" -ne 0 ]; then
        err_kind="$(grep -o 'nu::[a-z_:]*' "$err_b" | head -1)"
        err_msg="$(grep -m1 -E '^\s+x ' "$err_b" | sed 's/^[[:space:]]*x[[:space:]]*//')"
        echo "   bad : CAUGHT (exit $code_b, ${err_kind:-no nu error code}${err_msg:+: $err_msg})"
    elif ! diff -u "$expected" "$out_b" >/dev/null 2>&1; then
        echo "   bad : CAUGHT (exit 0 but WRONG OUTPUT - silent mistake)"
        echo "         expected: $(head -c 120 "$expected" | tr '\n' ' ')"
        echo "         actual  : $(head -c 120 "$out_b" | tr '\n' ' ')"
    else
        echo "   bad : NOT CAUGHT - bad variant produced the correct result!"
        ok=0
    fi

    if [ "$ok" -eq 1 ]; then
        pass=$((pass + 1))
        echo "   -> PASS"
    else
        fail=$((fail + 1))
        echo "   -> FAIL"
    fi
    echo
done

rm -f "$HERE"/.out.* "$HERE"/.err.*

echo "================================"
echo "cases: $((pass + fail))  passed: $pass  failed: $fail"
if [ "$fail" -gt 0 ]; then
    exit 1
fi
echo "all cases: bad variant caught, good variant passes"
