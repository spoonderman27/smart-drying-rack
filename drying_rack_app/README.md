# Smart Drying Rack app

Flutter dashboard for our KP44302 smart drying rack. It reads the rack's data
from Blynk Cloud, sends commands back through Blynk, shows the ESP32-CAM
stream, and gets the weather forecast from Open-Meteo.

## What's on the screen

Four tabs at the bottom, so each screen does one job:

- **Home**: a sky picture that shows what the rack is doing (raining, rain on
  the way, drying outside, dry, empty, cold or manual), status chips, and
  while the clothes dry, bars that fill as the weight stays the same. Below
  it, two big Inside / Outside tiles to move the rack, the automatic mode
  switch, the sensors (weight with a trend line, temperature, humidity, fan)
  and a small weather card that opens the Weather tab.
- **Camera**: live view from the ESP32-CAM (same Wi-Fi only), with tips.
- **Weather**: temperature, sky, a bar for the chance of rain in the next 3
  hours, three clear choices for what the rack does when rain is expected,
  and a "Pretend rain is coming" switch for the demo.
- **Settings**: how long the rack stays out between weigh-ins (15 s to
  30 min), how heavy
  something must be to count as clothes (10 to 100 g), a button to zero the
  scale, fan Automatic / Always on / Always off, bringing the rack in when
  it's cold, "How it works" in four steps, and connection details.

The **?** button at the top explains how the rack works. Pull down on any tab
to refresh. Pop-up messages appear when rain starts, rain is on the way, it
gets cold, the rack goes out or the clothes are dry.

## How the rack decides the clothes are dry

The load cell only feels the clothes when the rack is inside. So while the
clothes dry outside, the rack comes in at every check (set in Settings),
waits 5 s for the clothes to stop swinging, weighs them and goes back out.
One weigh-in takes about 10 s.

Each weigh-in is compared with the last weight that went down. If the weight
hasn't dropped by at least 2 g for 2 checks in a row, the clothes are dry:
the rack stays inside and Blynk sends "Clothes are dry!".

    50g -> 45g -> 41g -> 38g -> 38g -> 38g   (dry at the last one)

Use 15 s or 30 s for the demo and 30 min for real clothes. Real clothes lose
water slowly, so very short checks can call them dry too early.

## Blynk datastreams

| Pin | Data                                                  |
|-----|-------------------------------------------------------|
| V0  | Status text from the board                            |
| V1  | Weight (g)                                            |
| V2  | Temperature (°C)                                      |
| V3  | Rack position (1 = in)                                |
| V4  | Humidity (%)                                          |
| V5  | Automatic mode (1 = on)                               |
| V6  | Fan mode (0 Auto, 1 On, 2 Off)                        |
| V7  | Camera stream link (String), sent by the ESP32-CAM    |
| V8  | Cold limit in °C (0 = off)                            |
| V9  | Seconds outside between weigh-ins (15 to 3600)        |
| V10 | When rain is forecast (0 Ignore, 1 Keep in, 2 Bring in) |
| V11 | Rain expected (0/1), sent by this app                 |
| V12 | Zero the scale (the app sends 1, the board sets it back to 0) |
| V13 | Hang weight (g): at least this much counts as clothes (10 to 100) |

## Setup

This folder has the app's code, `pubspec.yaml` and the logo. The Android
and iOS folders are made by Flutter on your computer:

1. `cd drying_rack_app`
2. `flutter create .` (adds the android, ios and other folders; your `lib/`,
   `test/` and `pubspec.yaml` stay as they are)
3. `flutter pub get`
4. Put your Blynk server and token in `lib/config.dart` (`blynkServer`,
   `blynkToken`). Don't commit the real token. The camera link comes from
   V7 by itself; `defaultCameraUrl` is only a fallback. The weather place is
   also set there (UMS, Kota Kinabalu by default).
5. In `android/app/src/main/AndroidManifest.xml`:
   - add `<uses-permission android:name="android.permission.INTERNET"/>`
     just under the opening `<manifest ...>` tag
   - add `android:usesCleartextTraffic="true"` inside the `<application`
     tag (the camera stream is plain HTTP)
6. `flutter analyze`, `flutter test`, then `flutter run`

Already have the Flutter project? Copy `lib/`, `test/` and `assets/` over it
instead, and make sure `pubspec.yaml` has `http` and the logo asset.

Release APK: `flutter build apk --release`
(output: `build/app/outputs/flutter-apk/app-release.apk`)

## Notes

- Each Blynk refresh uses one Blynk message: about 840 an hour while the app
  is open. Polling stops when the app goes to the background.
- The forecast reaches the board only while the app is open (it's sent every
  10 minutes). The board ignores a forecast older than 30 minutes, and the
  rain sensor always works on its own.
- Open-Meteo is free for non-commercial use and needs no key.
- Push notifications still come from the Blynk app. This app only shows
  pop-ups while it's open.
- The token in `lib/config.dart` is a placeholder in this repo. Keep your
  real token out of GitHub.
