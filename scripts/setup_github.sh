#!/usr/bin/env bash
# One-command GitHub setup: creates the repo, pushes all branches, invites the team, protects main and develop.
# Needs: git, GitHub CLI (https://cli.github.com) and `gh auth login` done once.
#
# Usage (run from the repo root):
#   OWNER=shivansh-gh SHIVANSH=shivansh-gh SHREYANSH=shreyansh-gh OM=om-gh SHOURYA=shourya-gh \
#   VISIBILITY=private bash scripts/setup_github.sh
set -euo pipefail

: "${OWNER:?set OWNER to the GitHub username or organization that will own the repo}"
: "${SHIVANSH:?set SHIVANSH to Shivansh's GitHub username}"
: "${SHREYANSH:?set SHREYANSH to Shreyansh's GitHub username}"
: "${OM:?set OM to Om's GitHub username}"
: "${SHOURYA:?set SHOURYA to Shourya's GitHub username}"
REPO_NAME="${REPO_NAME:-pashusuraksha}"
VISIBILITY="${VISIBILITY:-private}"      # private or public

echo "1/5 Filling GitHub usernames into .github/CODEOWNERS"
sed -i.bak \
  -e "s/@SHIVANSH_GITHUB/@${SHIVANSH}/g" -e "s/@SHREYANSH_GITHUB/@${SHREYANSH}/g" \
  -e "s/@OM_GITHUB/@${OM}/g" -e "s/@SHOURYA_GITHUB/@${SHOURYA}/g" .github/CODEOWNERS
rm -f .github/CODEOWNERS.bak
git checkout main
git add .github/CODEOWNERS
git commit -m "ci: set CODEOWNERS usernames" || true
# keep develop and the starter branches in sync with main
for b in develop shivansh/backend-setup shreyansh/app-setup om/website-setup shourya/content-setup; do
  git checkout "$b" && git merge --no-edit main
done
git checkout main

echo "2/5 Creating the GitHub repo and pushing all branches"
gh repo create "${OWNER}/${REPO_NAME}" "--${VISIBILITY}" --source=. --remote=origin
git push -u origin --all

echo "3/5 Making develop the default branch"
gh repo edit "${OWNER}/${REPO_NAME}" --default-branch develop

echo "4/5 Inviting collaborators (write access)"
for u in "$SHREYANSH" "$OM" "$SHOURYA" "$SHIVANSH"; do
  if [ "$u" != "$OWNER" ]; then
    gh api -X PUT "repos/${OWNER}/${REPO_NAME}/collaborators/${u}" -f permission=push >/dev/null && echo "  invited $u"
  fi
done

echo "5/5 Protecting main and develop (pull request + 1 approval required)"
for b in main develop; do
  gh api -X PUT "repos/${OWNER}/${REPO_NAME}/branches/${b}/protection" --input - >/dev/null <<JSON || echo "  could not protect ${b} (private repos need a paid GitHub plan; set it manually under Settings > Branches)"
{ "required_status_checks": null, "enforce_admins": false,
  "required_pull_request_reviews": { "required_approving_review_count": 1, "require_code_owner_reviews": false },
  "restrictions": null }
JSON
done
echo "Done: https://github.com/${OWNER}/${REPO_NAME}"
