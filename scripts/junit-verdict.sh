#!/usr/bin/env bash
# SPDX-FileCopyrightText: 2026 Mattia Egloff <mattia.egloff@pm.me>
#
# SPDX-License-Identifier: GPL-3.0-or-later

# junit-verdict.sh — decide a test job from the JUnit file its result
# bundle was converted to.
#
# Usage: junit-verdict.sh <label> <results.xml> <xcodebuild exit code>
#
# xcodebuild's own exit code is not the verdict: it returns 65 for
# logarchive noise on runs whose tests all passed, so the jobs read the
# converted results instead. They used to accept any file that existed:
# the conversion ran as `xcresultparser ... > results.xml || true`, which
# leaves an empty file when the parser fails, and an empty file has no
# failures in it, so the job printed "All tests passed"
# (vauchi/private#203). A verdict now needs results that name at least one
# executed test.
#
# Exit 0: at least one test ran and none failed or errored.
# Exit 1: a test failed or errored.
# Exit 2: no usable results; the gate did not run.

set -uo pipefail

label="${1:?usage: junit-verdict.sh <label> <results.xml> <xcodebuild exit code>}"
results="${2:?usage: junit-verdict.sh <label> <results.xml> <xcodebuild exit code>}"
xcode_exit="${3:?usage: junit-verdict.sh <label> <results.xml> <xcodebuild exit code>}"

if [ ! -s "$results" ]; then
    echo "❌ ${label}: no results in ${results} (xcodebuild exit ${xcode_exit}); the tests did not report"
    exit 2
fi

executed=$(grep -c '<testcase' "$results" || true)
if [ "$executed" -eq 0 ]; then
    echo "❌ ${label}: ${results} names no executed test (xcodebuild exit ${xcode_exit})"
    exit 2
fi

failures=$(grep -c 'failures="[1-9]' "$results" || true)
errors=$(grep -c 'errors="[1-9]' "$results" || true)
if [ "$failures" -gt 0 ] || [ "$errors" -gt 0 ]; then
    echo "❌ ${label} failed (${failures} failure suites, ${errors} error suites)"
    exit 1
fi

if [ "$xcode_exit" -ne 0 ]; then
    echo "✅ ${label}: ${executed} test results, none failed (xcodebuild exit ${xcode_exit} was logarchive noise)"
else
    echo "✅ ${label}: ${executed} test results, none failed"
fi
