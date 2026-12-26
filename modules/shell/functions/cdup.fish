function cdup --description 'cd upwards looking for a project root'
    set -l dir (path dirname $PWD)

    while test "$dir" != /
        if test -e "$dir/.git" -o -e "$dir/justfile"
            cd "$dir"
            return
        end

        set dir (path dirname "$dir")
    end
end
