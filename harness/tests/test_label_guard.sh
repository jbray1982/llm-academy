#!/usr/bin/env bash
# Exercise the shipped checks through verify_stage, without contacting GitHub.
harness_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$harness_dir/lib/verify.sh"

_check_label_guard() (
  local expected="$1" gh_status="$2" mock_labels="$3"
  local tmp verdict
  tmp="$(mktemp -d)" || return 1
  trap 'rm -f "$tmp/checks"; rmdir "$tmp"' EXIT

  gh() {
    [[ "$1 $2 $3" == "issue view 42" ]] || return 1
    [ -z "$mock_labels" ] || printf '%s\n' "$mock_labels"
    return "$gh_status"
  }

  yq -e -o=json '.stages[] | select(.name == "label-guard" and .on_fail == "defer") | .verify.checks' \
    "$harness_dir/config/default.yaml" > "$tmp/checks" || return 1
  verdict="$(verify_stage "$tmp" "$tmp" 42 "")" || return 1
  jq -e --argjson expected "$expected" \
    '(.checks | length) > 0 and .passed == $expected' <<< "$verdict" >/dev/null || {
    echo "$verdict"; return 1; }
)

test_label_guard_defers_on_lookup_error() {
  _check_label_guard false 4 ''
}

test_label_guard_defers_on_partial_output_and_failure() {
  _check_label_guard false 1 'bug'
}

test_label_guard_accepts_empty_and_unrelated_labels() {
  _check_label_guard true 0 '' &&
    _check_label_guard true 0 $'bug\nhelp wanted'
}

test_label_guard_defers_on_either_blocking_label() {
  _check_label_guard false 0 $'bug\nplanning' &&
    _check_label_guard false 0 $'product-decision-review\nbug'
}
