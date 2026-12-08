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
printf 'create_table :widgets do |t|\n  t.strng :name\nend\n' > db/001_widgets.rb; c "Add widgets migration"
printf 'class Widget\n  # TODO\nend\n' > app/widget.rb; c "WIP model"
sed -i 's/strng/string/' db/001_widgets.rb; c "fix migration typo"
printf 'class Widget\n  def name; @name; end\nend\n' > app/widget.rb
printf 'class WidgetsController\n  def index; Widget.all; end\nend\n' > app/widgets_controller.rb; c "widgets controller"
echo 'puts "DEBUG widgets"' >> app/widgets_controller.rb; c "debug logging"
git checkout -q master; echo "class Account; end" > app/account.rb; c "Add account model"; git push -q origin master; git checkout -q ENG-123-widgets
git merge -q --no-edit master
git push -q -u origin ENG-123-widgets
git revert --no-edit HEAD~1 -m 1 >/dev/null 2>&1 || git revert --no-edit $(git log --format=%H --grep='debug logging' -1) >/dev/null
printf 'describe WidgetsController do\n  it { expect(1).to eq 1 }\nend\n' > spec/widgets_controller_spec.rb; c "specs"
printf 'class WidgetsController\n  def index\n    Widget.all\n  end\nend\n' > app/widgets_controller.rb; c "review fixes"
printf '<ul class="widgets"></ul>\n' > app/dashboard.html; c "dashboard UI"
git push -q origin ENG-123-widgets
