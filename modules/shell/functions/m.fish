function m --description 'Make a directory and cd into it'
    mkdir -p -- $argv[1] && z $argv[1]
end
