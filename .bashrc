# Agents run their commands in bash; zsh is for the human at the terminal.
#
# Claude Code sources this file and applies every alias, function and shell
# option it finds to each agent command, so it holds none. Shortcuts for
# typing go in .zshrc, where agents never see them.
#
# Variables set here do not reach agent commands either: they get the
# environment Claude Code was started in, PATH included.
