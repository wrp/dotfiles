# Startup file for interactive non-login shells

# This is getting read for non-interactive shells via ssh
# From bash(1):
#    Bash  attempts  to  determine  when it is being run with its
#    standard input connected to a network connection, as when executed
#    by the remote shell daemon, usually rshd, or the secure shell
#    daemon sshd.  If bash determines it is being run in this fashion,
#    it reads  and executes commands from ~/.bashrc, if that file
#    exists and is readable.  It will not do this if invoked as sh.
#    The --norc option may be used to inhibit this behavior, and the
#    --rcfile option may be used to force another file to be read, but
#    neither rshd nor sshd  generally  invoke  the  shell  with those
#    options or allow them to be specified.
#
# But this should only be used in interactive shells, so make it explicit.
case "$-" in *i*) : ;; *) return 0 ;; esac

wrp_start_time=$EPOCHREALTIME
if test -n "$V"; then
	perl -MPOSIX=strftime -E 'say strftime("%FT%T%z", localtime) .
		": Re-reading .bashrc"'
fi

unalias -a   # Remove all existing aliases
complete -r  # Remove all existing completion specs

unset_functions() {
	while read func; do
		test "${func#__bp}" = "$func" || continue
		unset -f "$func"
	done <<- EOF
	$(compgen -A function)
	EOF
}

unset_functions
unset PS1    # Set PS1 from ~.bashd/PS1
read_file() { local f; for f; do if test -f "$f"; then . "$f"; fi; done; }
read_file "$HOME"/.bash-local-pre
read_file "$HOME"/.bashd/colors
read_file "$HOME"/.bash-functions
read_file "$HOME"/.bash-env
read_file "$HOME"/.bash-interactive-functions
read_file "$HOME"/.bash-completions
read_file "$HOME"/.bashd/*
read_file "$HOME"/.bash-local

write_hist_file
set -o vi
set -o physical # make pwd do the right thing w.r.t. symbolic links
shopt -s histappend
shopt -s cmdhist
shopt -s checkwinsize
shopt -s histverify
shopt -s cdable_vars 2> /dev/null
shopt -s direxpand 2> /dev/null # prevent tab expand from expanding $D to \$D
# set +H      # disable history expansion

trap archive-bash-history 0
trap 'V=1 SKIP_SECRETS=1 . "$HOME"/.bashrc' SIGUSR1
trap '. "$HOME"/.bashd/PS1; window-title; "$HOME"/scripts/set-tmux-width' SIGWINCH
check_directory_existence $HOME/.config git vim
check_directory_existence $HOME/.run vim/{swap,backup,undo}

# bash-preexec provides zsh-like 'preexec' (before each interactive command,
# once for the whole command) and 'precmd' (before each prompt) hooks.
# From its install it owns the DEBUG trap and PROMPT_COMMAND: add hooks
# via preexec_functions/precmd_functions, not by overriding them.
# On bash >= 5.3 preexec hooks in via PS0 instead of the DEBUG trap.
read_file "$HOME"/dotfiles/lib/bash-preexec.sh
preexec_functions+=(preexec_window_title before_cmd)
precmd_functions+=(after_cmd)

# in gr-all, devbox runs a project's init_hook after this file and
# defines a lot of silly aliases.  Remove them before a prompt is
# displayed so that any aliases that shadow utilities called in
# the expansion of PS1 are not in place.
# preexec is too late: aliases are expanded when the line is parsed.
devbox_unalias() {
	test -n "$DEVBOX_SHELL_ENABLED" || return 0
	test -z "$__devbox_unaliased" || return 0
	unalias -a   # Remove all existing aliases
	__devbox_unaliased=1
}
precmd_functions+=(devbox_unalias)

window-title

if test "${BASH_VERSINFO[0]}" -lt 5; then
	if test "$(bash -c 'echo $BASH_VERSINFO')" -ge 5; then
		exec bash
	fi
	warn "You are using bash version $BASH_VERSION.  It is obsolete!"
fi
return 0
