#!/usr/bin/env bash
# SPDX-FileCopyrightText: 2026 Mattia Egloff <mattia.egloff@pm.me>
#
# SPDX-License-Identifier: GPL-3.0-or-later

# The unit and UI jobs take their verdict from scripts/junit-verdict.sh.
# Each case below is a way the old inline check reported success without
# a test having run, or the verdict it must still give
# (vauchi/private#203).

set -uo pipefail

verdict="$(cd "$(dirname "$0")/.." && pwd)/scripts/junit-verdict.sh"
scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
pass=0
fail=0

expect() {
    name="$1"
    wanted="$2"
    file="$3"
    xcode_exit="$4"
    bash "$verdict" "Tests" "$file" "$xcode_exit" > "$scratch/out.log" 2>&1
    got=$?
    if [ "$got" = "$wanted" ]; then
        pass=$((pass + 1))
    else
        fail=$((fail + 1))
        echo "FAIL: $name: expected exit $wanted, got $got" >&2
        cat "$scratch/out.log" >&2
    fi
}

cat > "$scratch/green.xml" <<'XML'
<?xml version="1.0" encoding="UTF-8"?>
<testsuites name="VauchiTests" tests="2" failures="0" errors="0">
  <testsuite name="CardTests" tests="2" failures="0" errors="0">
    <testcase classname="CardTests" name="testShowsName" time="0.01"/>
    <testcase classname="CardTests" name="testShowsEmail" time="0.01"/>
  </testsuite>
</testsuites>
XML

cat > "$scratch/red.xml" <<'XML'
<?xml version="1.0" encoding="UTF-8"?>
<testsuites name="VauchiTests" tests="2" failures="1" errors="0">
  <testsuite name="CardTests" tests="2" failures="1" errors="0">
    <testcase classname="CardTests" name="testShowsName" time="0.01"/>
    <testcase classname="CardTests" name="testShowsEmail" time="0.01"><failure message="wrong"/></testcase>
  </testsuite>
</testsuites>
XML

cat > "$scratch/errored.xml" <<'XML'
<?xml version="1.0" encoding="UTF-8"?>
<testsuites name="VauchiTests" tests="1" failures="0" errors="1">
  <testsuite name="CardTests" tests="1" failures="0" errors="1">
    <testcase classname="CardTests" name="testShowsName" time="0.01"><error message="crash"/></testcase>
  </testsuite>
</testsuites>
XML

cat > "$scratch/no-tests.xml" <<'XML'
<?xml version="1.0" encoding="UTF-8"?>
<testsuites name="VauchiTests" tests="0" failures="0" errors="0">
</testsuites>
XML

: > "$scratch/empty.xml"

expect "tests ran and passed" 0 "$scratch/green.xml" 0
expect "tests passed while xcodebuild returned its logarchive 65" 0 "$scratch/green.xml" 65
expect "a failed test" 1 "$scratch/red.xml" 65
expect "an errored test" 1 "$scratch/errored.xml" 65
expect "the parser failed and left an empty file" 2 "$scratch/empty.xml" 65
expect "the parser failed and xcodebuild returned 0" 2 "$scratch/empty.xml" 0
expect "no results file at all, xcodebuild returned 0" 2 "$scratch/absent.xml" 0
expect "results that name no executed test" 2 "$scratch/no-tests.xml" 0

echo "junit-verdict: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
