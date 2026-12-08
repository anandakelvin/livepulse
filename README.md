<img src="App/Assets.xcassets/AppIcon.appiconset/icon.png" width="96" alt="LivePulse icon">

# LivePulse

A heart rate complication for Apple Watch. Tap it to go live.

Outside a workout, most Apple Watches measure heart rate only every few minutes, and watchOS lets an app refresh its complication in the background about four times an hour. Together, the number on your watch face can be 10 to 20 minutes old. With LivePulse, one tap gets you a live number, and you can always tell an old number from a new one.

<p>
  <img src="docs/watch-face.png" width="200" alt="Watch face with two LivePulse complications showing 64 BPM">
  <img src="docs/app.png" width="200" alt="LivePulse app showing 62 BPM, live until 11.29, with a Stop button">
</p>

<sub>Screenshots from the watchOS simulator.</sub>

## How it works

LivePulse has two modes.

**Smart mode** (default) saves battery:

- **Most of the time,** the complication shows the latest reading from Apple Health, usually one the watch took by itself.
- **When you tap it,** LivePulse goes live for 5 minutes, then stops by itself.

**Always live** stays live until you stop it, and uses a lot more battery.

Going live means running a workout session in the background:

- During a workout, the watch measures heart rate about every 5 seconds.
- An app that is running a workout can [reload its complication without using up its refresh budget](https://developer.apple.com/forums/thread/819899).
- The workout is discarded at the end, so it isn't saved to Fitness.

### New or old?

After 2 minutes without a new reading, the complication shows the number's age, such as `2m+`, `10m+` or `1h+`. No age means the number is new.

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
5. Add the LivePulse complication to your watch face. From now on, tap it to go live.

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

| Setting | Mode | Options | Default |
| --- | --- | --- | --- |
| Live for | Smart | 1, 5 or 15 minutes | 5 minutes |
| Always live | Both | On or off | Off |
| Update watch face | Always live | 5, 15, 30 or 60 seconds | 15 seconds |
| Stop by itself | Always live | Never, or after 1, 2, 4 or 8 hours | Never |

While live, it also stops at 10% battery, or after 10 minutes without a reading.

## Good to know

- **Battery:** the heart rate sensor runs the whole time LivePulse is live, and apps can't turn it off during a workout session. In Always live mode, an Apple Watch Series 9 lost about 12% an hour.
- **Low Power Mode:** leave it off in Smart mode. It stops the watch's own heart rate readings.
- **Other workouts:** the watch runs one workout at a time. Going live, which includes tapping the complication in Smart mode, ends any other workout. Starting another workout ends LivePulse's live session.
- **Activity rings:** going live can move them.
- **Return to app:** watchOS may bring LivePulse back on screen while it's live. To stay on your watch face, turn off Return to App for LivePulse under Return to Clock in the Watch app's General settings.

LivePulse is not a medical device. Don't use it for diagnosis or emergencies.

## License

[MIT](LICENSE)
