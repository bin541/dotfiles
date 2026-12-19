# ~/.bash_profile
# @author bin

# use vulkan start sway
#export WLR_RENDERER=vulkan

# start sway
[[ -f ~/.bashrc ]] && . ~/.bashrc

if [ "$(tty)" = "/dev/tty1" ]; then
    read -p "start sway? [y/n] " -n 1 -r
    echo
    if [[ $REPLY =~ ^[Yy]$ ]]; then
        exec sway
    fi
fi
