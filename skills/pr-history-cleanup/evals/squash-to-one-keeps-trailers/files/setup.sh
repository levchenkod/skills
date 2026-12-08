#!/usr/bin/env bash
# Usage: setup.sh <dir>. Builds <dir>/origin.git (bare) and <dir>/repo (clone, on the feature branch).
set -eu
D="$1"; rm -rf "$D/origin.git" "$D/repo" "$D/other"; mkdir -p "$D"
export GIT_AUTHOR_NAME="Dev One" GIT_AUTHOR_EMAIL="dev1@example.com" GIT_COMMITTER_NAME="Dev One" GIT_COMMITTER_EMAIL="dev1@example.com"
git init -q --bare -b master "$D/origin.git"
git clone -q "$D/origin.git" "$D/repo" 2>/dev/null
cd "$D/repo"
c() { git add -A && git commit -q -m "$1"; }
mkdir -p app spec db
echo "# Widgets app" > README.md; echo "class App; end" > app/app.rb; c "Initial commit"
echo "class User; end" > app/user.rb; c "Add user model"
git push -q origin master
git checkout -q -b ENG-123-widgets
printf 'class Widget; end\n' > app/widget.rb; git add -A; git commit -q -m "ENG-123 Add widget model" -m "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
printf 'describe Widget do; end\n' > spec/widget_spec.rb; git add -A; git commit -q -m "ENG-123 Add widget spec" -m "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
echo "# lint" >> app/widget.rb; git add -A; GIT_AUTHOR_NAME="Dev Two" GIT_AUTHOR_EMAIL="dev2@example.com" git commit -q -m "rubocop" -m "Co-Authored-By: Pair Person <pair@example.com>"
git push -q -u origin ENG-123-widgets
