#!/usr/bin/env bash
# PostToolUse hook for Edit/Write: format the edited .nix file with nixfmt and
# report statix findings back to Claude. Exit 2 only surfaces output; edits are never undone.
input=$(cat)
file=$(printf '%s' "$input" | python3 -c 'import json,sys; print(json.load(sys.stdin).get("tool_input",{}).get("file_path",""))' 2>/dev/null)

case "$file" in
  *hardware-configuration.nix) exit 0 ;;
  *.nix) ;;
  *) exit 0 ;;
esac
[ -f "$file" ] || exit 0

if ! command -v nixfmt >/dev/null || ! command -v statix >/dev/null; then
  echo "nixfmt/statix not installed (brew install nixfmt statix); skipped formatting $file" >&2
  exit 2
fi

nixfmt "$file" >/dev/null 2>&1

if ! out=$(statix check "$file" 2>&1); then
  printf 'statix findings in %s:\n%s\n' "$file" "$out" >&2
  exit 2
fi
exit 0
