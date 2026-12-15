function __rmd_confirm --argument-names prompt
    # Returns 0 for yes, 1 for no, 2 for cancel (ctrl-c / ctrl-d).
    read -l -P "$prompt [y/N]: " answer; or return 2
    contains -- $answer y Y
end

function rmd --description 'Remove current working directory, cleaning up worktrees and branches'
    set -l dir (pwd -P)

    # Worktrees under $dir whose repo lives elsewhere (e.g. ~/r/<repo> via wt),
    # as "<common git dir>\t<worktree path>". Repos whose git dir is inside
    # $dir go away with it and need no cleanup.
    set -l wts
    for dotgit in (find $dir -name node_modules -prune -o -name .git -prune -print)
        set -l repo (path dirname $dotgit)
        set -l common (git -C $repo rev-parse --path-format=absolute --git-common-dir 2>/dev/null)
        or continue
        string match -q -- "$dir/*" $common; and continue
        set -a wts "$common"\t"$repo"
    end

    # "<common git dir>\t<branch>"
    set -l del_branches
    for entry in $wts
        set -l parts (string split \t -- $entry)
        set -l branch (git -C $parts[2] symbolic-ref -q --short HEAD)
        or continue

        # A merged PR whose head is exactly this branch's tip is safe to delete
        # without asking. Squash/rebase merges leave the branch unmerged in git
        # terms, so ask GitHub rather than relying on `git branch --merged`.
        set -l tip (git --git-dir=$parts[1] rev-parse $branch)
        set -l url (git --git-dir=$parts[1] remote get-url origin 2>/dev/null)
        set -l slug (string replace -rf '^.*github\.com[:/](.+?)(\.git)?$' '$1' -- $url)
        set -l pr
        if test -n "$slug"
            set pr (gh pr list -R $slug --head $branch --state merged --limit 1 --json number,headRefOid --jq '.[] | "\(.number) \(.headRefOid)"' 2>/dev/null | string split ' ')
            if test "$pr[2]" = "$tip"
                echo "Will delete branch $branch in $parts[1] (PR #$pr[1] merged)"
                set -a del_branches "$parts[1]"\t"$branch"
                continue
            end
        end

        set -l unpushed (git --git-dir=$parts[1] rev-list --count $branch --not --remotes)
        set -l note "$unpushed commits not on any remote"
        set -q pr[1]; and set note "$note, PR #$pr[1] merged but branch has moved since"
        __rmd_confirm "Delete branch $branch in $parts[1] ($note)?"
        switch $status
            case 0
                set -a del_branches "$parts[1]"\t"$branch"
            case 2
                echo Aborted.
                return 1
        end
    end

    # Stale worktrees left behind by directories removed without rmd.
    set -l prune_commons
    for common in (string split -f1 \t -- $wts | sort -u)
        set -l stale (git --git-dir=$common worktree prune --dry-run --verbose 2>&1)
        set -q stale[1]; or continue
        printf '  %s\n' $stale
        __rmd_confirm "Prune these stale worktrees in $common?"
        switch $status
            case 0
                set -a prune_commons $common
            case 2
                echo Aborted.
                return 1
        end
    end

    if set -q wts[1]
        echo "Worktrees that will be removed:"
        printf '  %s\n' (string split -f2 \t -- $wts)
    end
    if not __rmd_confirm "Delete $dir?"
        echo Aborted.
        return 1
    end

    cd ..
    for entry in $wts
        set -l parts (string split \t -- $entry)
        git --git-dir=$parts[1] worktree remove --force --force $parts[2]
    end
    rm -rf -- $dir
    for common in $prune_commons
        git --git-dir=$common worktree prune --verbose
    end
    for entry in $del_branches
        set -l parts (string split \t -- $entry)
        git --git-dir=$parts[1] branch -D $parts[2]
    end
end
