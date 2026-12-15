function wt --description 'Add a detached worktree of ~/r/<repo> at origin into CWD, cloning from GitHub if needed'
    if test (count $argv) -ne 1
        echo "usage: wt [owner/]repo" >&2
        return 1
    end
    set -l slug
    set -l name $argv[1]
    if string match -q -- '*/*' $name
        set slug $name
        set name (path basename $name)
    end
    set -l bare ~/r/$name

    if test -d $bare
        if test -n "$slug"
            set -l url (git -C $bare remote get-url origin)
            string match -qi -- "*/$slug" (string replace -r '\.git$' '' -- $url)
            or echo "wt: warning: using existing $bare whose origin is $url" >&2
        end
    else
        if test -z "$slug"
            for owner in (gh api user --jq .login) (gh api user/orgs --paginate --jq '.[].login')
                # nameWithOwner resolves transfer/rename redirects to the canonical repo
                set slug (gh repo view $owner/$name --json nameWithOwner --jq .nameWithOwner 2>/dev/null)
                and break
            end
            if test -z "$slug"
                echo "wt: $name not found in ~/r or on GitHub" >&2
                return 1
            end
        end
        gh repo clone $slug $bare -- --bare; or return
    end

    # Bare clones don't track remote branches by default, so origin/HEAD
    # wouldn't exist. Idempotent, also fixes up older bare clones.
    git -C $bare config --replace-all remote.origin.fetch '+refs/heads/*:refs/remotes/origin/*'
    git -C $bare fetch --prune origin; or return
    git -C $bare remote set-head origin --auto >/dev/null; or return
    git -C $bare worktree add --detach $PWD/$name origin
end
