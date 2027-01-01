#!/usr/bin/env bash
# Asks for a site, words and what to narrow down by, and runs search, nd and view with the answers.
# What there is to choose from is asked of the tools. It adds nothing to them: each can be run on its own. Ctrl-D or Ctrl-C leaves at any question.
set -u

x="$(cd "$(dirname "$0")/.." && pwd)/bin/xochipilli"
cache="${XDG_CACHE_HOME:-$HOME/.cache}/xochipilli/captures"

# ask QUESTION [DEFAULT]: the answer is in $answer.
ask() {
  if ! read -r -e -p "$1 > " answer; then
    echo >&2
    exit 0
  fi
  answer="${answer#"${answer%%[![:space:]]*}"}"
  answer="${answer%"${answer##*[![:space:]]}"}"
  answer="${answer:-${2:-}}"
}

# number QUESTION DEFAULT LOW HIGH: asks until it is a whole number in the range.
number() {
  while :; do
    ask "$1" "$2"
    if [[ $answer =~ ^[0-9]{1,6}$ ]] && ((10#$answer >= $3 && 10#$answer <= $4)); then
      answer=$((10#$answer))
      return
    fi
    echo "a number from $3 to $4, please" >&2
  done
}

# choose QUESTION DEFAULT NAME...: one of the names, by its number or itself. $chosen is its index, or
# empty when there is no default and nothing was chosen.
choose() {
  local question="$1" default="$2" menu="" i
  shift 2
  local names=("$@")
  for i in "${!names[@]}"; do menu+="  ($((i + 1))) ${names[i]}"; done
  while :; do
    ask "$question$menu" "$default"
    chosen=""
    [ -n "$answer" ] || return 0
    for i in "${!names[@]}"; do
      if [ "$answer" = "$((i + 1))" ] || [ "$answer" = "${names[i]}" ]; then
        chosen=$i
        return
      fi
    done
    echo "a number or a name from the list, please" >&2
  done
}

# The tools are given no input: they would take the answers typed ahead.
mapfile -t sites < <("$x" search --sites </dev/null)
mapfile -t programs < <("$x" nd --menu </dev/null)
((${#sites[@]})) || exit 1
choose "site [1]:" 1 "${sites[@]#*$'\t'}"
site="${sites[chosen]%%$'\t'*}"

number "maximum number of items, 1-100 [20]" 20 1 100
max=$answer

dir="$cache/$site/$(date -u +%Y%m%dT%H%M%S)-$$"
while :; do
  ask "search terms"
  [ -n "$answer" ] || continue
  # One argument: the site is given the words as they were typed.
  "$x" search --max "$max" --out "$dir" "$site" "$answer" </dev/null >/dev/null && break
  rm -rf -- "$dir"
done

file="$dir/index.json"
step=0
while :; do
  choose "narrow down (Enter: go on):" "" "${programs[@]%%$'\x1f'*}"
  [ -n "$chosen" ] || break
  IFS=$'\x1f' read -r _ _ program kind a b c d <<<"${programs[chosen]}"
  arguments=()
  case "$kind" in
    number) # the question, the default, the lowest and the highest
      number "$a [$b]" "$b" "$c" "$d"
      arguments=("$answer")
      ;;
    list) # the list's name and its file
      if [ ! -e "$b" ]; then
        echo "$a is empty"
        ask "something to put in it (Enter: nothing)"
        [ -n "$answer" ] || continue
        match="$answer"
        ask "why (Enter: no reason)"
        "$x" nd --add "$a" "$match" "$answer" </dev/null || continue
      fi
      arguments=("$b")
      ;;
  esac
  # Every result is kept, so that what a step removed can be looked up.
  if "$x" nd "$program" "$file" "$dir/short-$((step + 1)).json" "${arguments[@]}" </dev/null; then
    step=$((step + 1))
    file="$dir/short-$step.json"
  fi
done

echo "$file"
while :; do
  ask "view it? (1) Y: view  (2) n: no, quit  [Y]" y
  case "$answer" in
    1 | [Yy] | [Yy]es) "$x" view "$file"; break ;;
    2 | [Nn] | [Nn]o | [Qq]) break ;;
  esac
done
echo "again: xochipilli view $file"
echo "remove what searches left: xochipilli clean"
