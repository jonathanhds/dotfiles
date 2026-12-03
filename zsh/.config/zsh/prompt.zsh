# Prevent Python virtualenv from polluting the prompt
export VIRTUAL_ENV_DISABLE_PROMPT=1

FUNCNEST=100

setopt PROMPT_SUBST

_git_prompt_info=""
_git_async_fd=0

_git_async_worker() {
  local branch="" ab="" flags="" line
  local ahead=0 behind=0
  local has_staged=0 has_unstaged=0 has_untracked=0

  # Single pass for branch, ahead/behind, and file status
  while IFS= read -r line; do
    case "$line" in
      "# branch.head "*)
        branch="${line#\# branch.head }"
        [[ "$branch" == "(detached)" ]] && branch=$(git rev-parse --short HEAD 2>/dev/null)
        ;;
      "# branch.ab "*)
        local counts="${line#\# branch.ab }"
        ahead="${${counts%% *}/+/}"
        behind="${${counts##* }/-/}"
        ;;
      "1 "*|"2 "*)
        local xy="${${line#* }%% *}"
        [[ "${xy[1]}" != "." ]] && has_staged=1
        [[ "${xy[2]}" != "." ]] && has_unstaged=1
        ;;
      "u "*)
        has_unstaged=1
        ;;
      "? "*)
        has_untracked=1
        ;;
    esac
  done < <(git status --porcelain=v2 --branch 2>/dev/null)

  [[ -z "$branch" ]] && return

  (( has_staged )) && flags+="+"
  (( has_unstaged )) && flags+="*"
  (( has_untracked )) && flags+="?"
  (( ahead > 0 )) && ab+="↑${ahead}"
  (( behind > 0 )) && ab+="↓${behind}"
  [[ -n "$ab" ]] && ab=" ${ab}"

  print -r -- " %F{yellow}(${branch}${flags}${ab})%f"
}

_git_async_callback() {
  local fd=$1
  local data=""
  IFS= read -r -u "$fd" data

  zle -F "$fd"
  exec {fd}<&-
  _git_async_fd=0

  if [[ "$_git_prompt_info" != "$data" ]]; then
    _git_prompt_info="$data"
    zle && zle reset-prompt
  fi
}

_git_async_precmd() {
  # Close any still-running background check from the previous prompt
  if (( _git_async_fd )); then
    zle -F "$_git_async_fd" 2>/dev/null
    exec {_git_async_fd}<&-
    _git_async_fd=0
  fi

  exec {_git_async_fd}< <(_git_async_worker)
  zle -F "$_git_async_fd" _git_async_callback
}

autoload -Uz add-zsh-hook
add-zsh-hook precmd _git_async_precmd

PS1='%F{blue}%~%f${_git_prompt_info} %(?.%F{green}.%F{red})%#%f '


