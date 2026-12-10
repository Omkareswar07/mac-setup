#!/usr/bin/env bash
# Developer-friendly macOS settings. Some need a logout to fully apply.
# (Adapted from mac-dev-setup/scripts/macos_defaults.sh.)
set -eo pipefail

# Dock: auto-hide quickly, small icons, no recent apps
defaults write com.apple.dock autohide -bool true
defaults write com.apple.dock autohide-delay -float 0
defaults write com.apple.dock autohide-time-modifier -float 0.3
defaults write com.apple.dock tilesize -int 36
defaults write com.apple.dock show-recents -bool false
defaults write com.apple.dock mru-spaces -bool false   # keep Spaces in fixed order
echo "    Dock: auto-hide, small icons, no recents"

# Finder: show extensions, path bar, status bar, list view, folders first
defaults write NSGlobalDomain AppleShowAllExtensions -bool true
defaults write com.apple.finder ShowPathbar -bool true
defaults write com.apple.finder ShowStatusBar -bool true
defaults write com.apple.finder FXPreferredViewStyle -string "Nlsv"
defaults write com.apple.finder _FXSortFoldersFirst -bool true
defaults write com.apple.finder FXEnableExtensionChangeWarning -bool false
chflags nohidden ~/Library 2>/dev/null || true
echo "    Finder: extensions, path bar, list view"

# Keyboard: fast key repeat, no autocorrect / smart quotes
defaults write NSGlobalDomain KeyRepeat -int 2
defaults write NSGlobalDomain InitialKeyRepeat -int 15
defaults write NSGlobalDomain NSAutomaticSpellingCorrectionEnabled -bool false
defaults write NSGlobalDomain NSAutomaticCapitalizationEnabled -bool false
defaults write NSGlobalDomain NSAutomaticDashSubstitutionEnabled -bool false
defaults write NSGlobalDomain NSAutomaticQuoteSubstitutionEnabled -bool false
echo "    Keyboard: fast repeat, no autocorrect"

# Screenshots: PNG, no shadow, saved to ~/Screenshots
mkdir -p "$HOME/Screenshots"
defaults write com.apple.screencapture location -string "$HOME/Screenshots"
defaults write com.apple.screencapture type -string "png"
defaults write com.apple.screencapture disable-shadow -bool true
echo "    Screenshots: ~/Screenshots as PNG"

# Trackpad: tap to click
defaults write com.apple.AppleMultitouchTrackpad Clicking -bool true
echo "    Trackpad: tap-to-click"

killall Dock Finder 2>/dev/null || true
