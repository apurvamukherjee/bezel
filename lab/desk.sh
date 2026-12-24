# Makes the build machine look like a Mac someone uses. Once per machine.
[ -f /tmp/desk ] && return; touch /tmp/desk
/tmp/tool modes | sort -u | tail -40
defaults write -g AppleShowScrollBars -string WhenScrolling
defaults write com.apple.universalaccess reduceTransparency -bool false 2>&1
defaults write com.apple.dock autohide -bool true; killall Dock
/tmp/tool hidpi 1512; sleep 2; /tmp/tool size
/tmp/tool wallpaper /tmp/wall.png; sleep 2
HOMEBREW_NO_AUTO_UPDATE=1 brew install -q --cask blackhole-2ch 2>&1 | tail -2
sudo killall coreaudiod; sleep 3; system_profiler SPAudioDataType | grep -E "^        [A-Z]|Default"
