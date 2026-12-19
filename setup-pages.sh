#!/bin/bash
set -euo pipefail
cd -P "$(dirname "$0")"
die() { echo "$*" >&2; exit 1; }
[[ "$PWD" == /Users/ttpho/Documents/LearnWithYouWeb ]] || die 'Sai thư mục.'
unset GH_TOKEN GITHUB_TOKEN GH_ENTERPRISE_TOKEN GITHUB_ENTERPRISE_TOKEN GH_REPO GIT_DIR GIT_WORK_TREE GIT_AUTHOR_NAME GIT_AUTHOR_EMAIL GIT_COMMITTER_NAME GIT_COMMITTER_EMAIL
export GH_HOST=github.com
owner=learn-with-you
name=$owner.github.io
repo=$owner/$name
url=https://$owner@github.com/$repo.git
if [[ ! -e .git ]]; then git init -b main; fi
[[ "$(git rev-parse --show-toplevel)" == "$PWD" && "$(git branch --show-current)" == main ]] || die 'Cần repo riêng trên nhánh main.'
export GH_CONFIG_DIR="$PWD/.git/gh-lwy"
mkdir -p -m 700 "$GH_CONFIG_DIR"
if [[ "$(gh api user --jq .login 2>/dev/null || true)" != "$owner" ]]; then
  echo 'Hãy đăng nhập đúng learn-with-you trên trình duyệt.'
  GIT_CONFIG_GLOBAL="$GH_CONFIG_DIR/gitconfig" gh auth login --hostname github.com --git-protocol https --web
fi
[[ "$(gh api user --jq .login)" == "$owner" ]] || die 'Sai tài khoản. Hãy chạy lại và chọn learn-with-you.'
id=$(gh api user --jq .id)
[[ "$id" =~ ^[0-9]+$ ]] || die 'Không xác định được ID.'
git config --local user.name "$owner"
git config --local user.email "$id+$owner@users.noreply.github.com"
git config --local credential.https://github.com.username "$owner"
key=credential.https://github.com.helper
git config --local --replace-all "$key" ''
git config --local --add "$key" "!env -u GH_TOKEN -u GITHUB_TOKEN GH_HOST=github.com GH_CONFIG_DIR='$GH_CONFIG_DIR' gh auth git-credential"
if ! git remote | grep -qx origin; then git remote add origin "$url"; fi
[[ "$(git remote get-url origin)" == "$url" && "$(git remote get-url --push --all origin)" == "$url" ]] || die 'Địa chỉ origin khác dự kiến.'
if ! git rev-parse --verify HEAD >/dev/null 2>&1; then
  git add -- index.html
  git commit -m 'Publish Learn With You homepage' --only -- index.html
fi
[[ "$(git ls-tree -r --name-only HEAD)" == index.html ]] || die 'Dừng vì commit chứa tệp khác.'
if ! gh api "repos/$repo" --silent 2>/dev/null; then
  gh api -X POST user/repos -f name="$name" -F private=false --silent
fi
[[ "$(gh api "repos/$repo" --jq .visibility)" == public ]] || die 'Repo chưa công khai.'
remote=$(GIT_TERMINAL_PROMPT=0 git ls-remote origin)
if [[ -z "$remote" ]]; then
  GIT_TERMINAL_PROMPT=0 git push -u origin main
elif [[ "$(git ls-remote origin refs/heads/main | cut -f1)" != "$(git rev-parse HEAD)" ]]; then
  die 'Repo đã có nội dung khác. Đã dừng để tránh ghi đè.'
fi
if ! gh api "repos/$repo/pages" --silent 2>/dev/null; then
  echo '{"build_type":"legacy","source":{"branch":"main","path":"/"}}' | gh api -X POST "repos/$repo/pages" --input - --silent
fi
gh api "repos/$repo/pages" --jq '{html_url,status,source}'
