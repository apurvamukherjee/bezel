# Makes the build machine look like a Mac someone uses. Once per machine.
[ -f /tmp/desk2 ] && return; touch /tmp/desk2
defaults write -g AppleShowScrollBars -string WhenScrolling
defaults write com.apple.universalaccess reduceTransparency -bool false 2>&1
defaults write com.apple.dock autohide -bool true; killall Dock
clang -fobjc-arc -framework AppKit -framework CoreGraphics lab/vdisplay.m -o /tmp/vdisplay && { nohup /tmp/vdisplay > /tmp/vdisplay.txt 2>&1 & sleep 5; }
cat /tmp/vdisplay.txt; /tmp/tool size
/tmp/tool wallpaper /tmp/wall.png; sleep 2
[ -d /Library/Audio/Plug-Ins/HAL/BlackHole2ch.driver ] || HOMEBREW_NO_AUTO_UPDATE=1 brew install -q --cask blackhole-2ch 2>&1 | tail -2
sudo killall coreaudiod; sleep 3; system_profiler SPAudioDataType | grep -E "^        [A-Z]|Default"
