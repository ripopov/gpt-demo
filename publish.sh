#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
repo=ripopov/gpt-demo
url=https://ripopov.github.io/gpt-demo
[[ $(git remote get-url origin) == "https://github.com/$repo.git" ]]
[[ -z $(git status --porcelain) ]] || { echo "Commit local changes first."; exit 1; }
gh auth status --hostname github.com
if ! gh api "repos/$repo" --silent; then
  gh repo create "$repo" --public
fi
[[ $(gh api "repos/$repo" --jq .visibility) == public ]] || { echo "Repository is not public."; exit 1; }
git -c credential.helper= -c 'credential.helper=!gh auth git-credential' push -u origin main
pages="repos/$repo/pages"
if gh api "$pages" --silent; then
  gh api -X PUT "$pages" -f build_type=legacy -f 'source[branch]=main' -f 'source[path]=/docs'
else
  gh api -X POST "$pages" -f 'source[branch]=main' -f 'source[path]=/docs'
fi
tmp=$(mktemp)
trap 'rm -f "$tmp"' EXIT
check_site() {
  for page in index.html demo1/index.html demo2/index.html; do
    path=${page#index.html}
    curl -fsSL --max-time 15 "$url/$path" -o "$tmp" && cmp -s "$tmp" "docs/$page" || return 1
  done
}
for attempt in {1..40}; do
  if check_site; then
    echo "Verified homepage and both demos at $url/"
    exit 0
  fi
  sleep 15
done
echo "Could not verify the deployment. Check https://github.com/$repo/actions"
exit 1
