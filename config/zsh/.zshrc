setopt shwordsplit
bindkey -v

export DOPPLER_ENV_LOGGING=1

pyclean() {
    find . -type f -name '*.py[co]' -delete -o -type d -name __pycache__ -delete
}

# oh-my-zsh's git plugin defines `gc`; replace it with add-all/commit/push.
unalias gc
gc() {
    git add --all
    git commit -m "$1"
    git push
}

gcx() {
    gc x
}

alias vim="nvim"
alias v="nvim"
alias cat="bat"
alias mkdir="mkdir -pv"
alias tmux="tmux -2"
alias tg="terragrunt"
alias tf="tofu"
alias k="kubectl"
# Always run the latest claude-code-nix rather than whatever is pinned/installed.
alias claude="nix run github:sadjow/claude-code-nix --no-sandbox -- --dangerously-skip-permissions"

# distant.nvim
dist() {
    ssh "$@" 'curl -L https://sh.distant.dev | sh -s -- --on-conflict overwrite'
}

# nix develop, but drop into zsh instead of bash
nd() {
    nix develop "$@" --command zsh
}
