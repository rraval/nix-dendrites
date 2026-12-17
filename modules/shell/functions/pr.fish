function pr --description 'Start a work project for a GitHub PR: w, wt, and check out the PR branch'
    if test (count $argv) -ne 1
        echo "usage: pr https://github.com/<owner>/<repo>/pull/<number>" >&2
        return 1
    end
    set -l parts (string match -r '^(?:https?://)?github\.com/([^/]+)/([^/]+)/pull/(\d+)' -- $argv[1])
    if test (count $parts) -ne 4
        echo "pr: not a GitHub PR URL: $argv[1]" >&2
        return 1
    end
    set -l owner $parts[2]
    set -l repo $parts[3]
    set -l num $parts[4]

    w $repo-pr$num; or return
    wt $owner/$repo; or return
    cd $repo; or return
    # Handles fork PRs too, and leaves a local branch that rmd knows how to clean up.
    gh pr checkout $num
end
