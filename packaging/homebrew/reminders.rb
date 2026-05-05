cask "reminders" do
  version "1.0.0"
  sha256 "209b84b374696ee46528067647d16de29db53ef58828a03814596504e9e65921"

  url "https://github.com/Javeth-CM/reminders_app/releases/download/v#{version}/Reminders-v#{version}-macos.zip"
  desc "macOS reminder, folder, tracker, and calendar app"
  homepage "https://github.com/Javeth-CM/reminders_app"

  app "Reminders.app"
end
