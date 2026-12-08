<img src="App/Assets.xcassets/AppIcon.appiconset/icon.png" width="96" alt="LivePulse icon">

# LivePulse

A heart rate complication for Apple Watch that stays up to date.

Outside a workout, most Apple Watches measure heart rate only every few minutes, and watchOS lets an app refresh its complication in the background about four times an hour. Together, the number on your watch face can be 10 to 20 minutes old. LivePulse brings that down to seconds.

<p>
  <img src="docs/watch-face.png" width="200" alt="Watch face with two LivePulse complications showing 64 BPM">
  <img src="docs/app.png" width="200" alt="LivePulse app showing 58 BPM and a Stop button">
  <img src="docs/settings.png" width="200" alt="LivePulse settings: Update watch face and Stop by itself">
</p>

<sub>Screenshots from the watchOS simulator.</sub>

## How it works

- LivePulse keeps a workout session running in the background. During a workout, the watch measures heart rate about every 5 seconds.
- An app that is running a workout can also [reload its complication without using up its refresh budget](https://developer.apple.com/forums/thread/819899).
- The workout is discarded when you stop, so it isn't saved to Fitness.
- If readings stop for 2 minutes, the complication shows how old the number is (`2m+`, `15m+`, `1h+`).

## Requirements

- Apple Watch on watchOS 10 or later, with Developer Mode on
- A Mac with Xcode and an Apple account

Tested on an Apple Watch Series 9 with watchOS 26.5, built with Xcode 26.4.

## Install

1. Clone the repo. Replace the bundle ID `ci.us.kelvin.livepulse` with your own, since an ID can belong to only one Apple account:

   ```bash
   git clone https://github.com/anandakelvin/livepulse.git
   cd livepulse
   grep -rl ci.us.kelvin.livepulse App Widget LivePulse.xcodeproj | xargs sed -i '' 's/ci\.us\.kelvin\.livepulse/com.yourname.livepulse/g'
   ```

2. Open `LivePulse.xcodeproj`. Under **Signing & Capabilities**, pick your team for both targets.
3. Choose your watch and press **Run**.
4. On the watch, open LivePulse, tap **Start** and allow Health access.
5. Add the LivePulse complication to your watch face.

With a free Apple account, the app may expire after 7 days. If it does, run it again from Xcode.

### If Xcode is stuck on "Fetching debug symbols"

The app is already built at that point. Cancel, then install it from Terminal:

```bash
xcrun devicectl list devices
xcrun devicectl device install app --device <watch identifier> \
  ~/Library/Developer/Xcode/DerivedData/LivePulse-*/Build/Products/Release-watchos/LivePulse.app
```

Use the identifier from the list. The watch's name often doesn't work.

## Settings

| Setting | Options | Default |
| --- | --- | --- |
| Update watch face | 5, 15, 30 or 60 seconds | 15 seconds |
| Stop by itself | Never, or after 1, 2, 4 or 8 hours | Never |

It also stops at 10% battery, or after 10 minutes without a reading.

## Good to know

- **Battery:** the heart rate sensor runs the whole time, and apps can't turn it off during a workout session. Expect noticeable drain.
- **Other workouts:** the watch runs one workout at a time. Starting one ends LivePulse, and starting LivePulse ends the other one.
- **Activity rings:** a running session can move them.
- **Return to app:** watchOS may bring LivePulse back on screen. To stay on your watch face, turn off Return to App for LivePulse under Return to Clock in the Watch app's General settings.

LivePulse is not a medical device. Don't use it for diagnosis or emergencies.

## License

[MIT](LICENSE)
