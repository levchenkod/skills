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
printf 'create_table :widgets\n' > db/001_widgets.rb; c "Add widgets migration"
echo "fix" >> db/001_widgets.rb; c "fixup migration"
printf 'class Widget; end\n' > app/widget.rb; c "Add widget model"
echo "# wip" >> app/widget.rb; c "wip"
git push -q -u origin ENG-123-widgets
# A teammate pushes to the same branch from another clone.
git clone -q "$D/origin.git" "$D/other" 2>/dev/null
( cd "$D/other" && git checkout -q ENG-123-widgets && GIT_AUTHOR_NAME="Teammate" GIT_AUTHOR_EMAIL="mate@example.com" GIT_COMMITTER_NAME="Teammate" GIT_COMMITTER_EMAIL="mate@example.com" sh -c 'echo "class WidgetPolicy; end" > app/widget_policy.rb && git add -A && git commit -q -m "Add widget policy" && git push -q origin ENG-123-widgets' )
rm -rf "$D/other"
# Local clone has not fetched the teammate's commit, and made one more of its own.
printf 'class Widget\n  def name; end\nend\n' > app/widget.rb; c "name method"
