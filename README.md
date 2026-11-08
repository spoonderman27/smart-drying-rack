# Smart Clothesline with Auto-Retract

An IoT drying rack built as a team prototype (2026). It swings the clothes line in when it starts to rain and back out to keep drying once the rain stops. When a load cell shows the clothes are dry, it pulls them in and reports "100% Dry". Everything can be watched and overridden from the Blynk app.

## Features

- Rain sensor triggers an immediate retract and an alert beep
- HX711 load cell weighs the laundry every second; at the dry target weight the rack retracts
- Blynk app: live weight, weather and drying status, manual in/out switch, camera stream
- 16x2 I2C LCD shows the mode, weather and weight on the device
- In progress: DHT22 temperature and humidity sensor plus a relay-switched 5 V fan

## Hardware and wiring (NodeMCU ESP8266)

| Part | Pin |
|---|---|
| Servo (swing arm) | D3 |
| Rain sensor (digital out) | D7 |
| HX711 DOUT / SCK | D6 / D5 |
| Buzzer | D0 |
| LCD I2C SDA / SCL | D2 / D1 |

## Setup

1. Install the ESP8266 board package and the Blynk, HX711, LiquidCrystal_I2C and Servo libraries in the Arduino IDE.
2. Create a Blynk template with datastreams V0 (weather), V1 (weight), V2 (status), V3 (manual switch) and V7 (camera URL).
3. Fill in `BLYNK_AUTH_TOKEN`, `ssid` and `pass` in `smart_clothesline/smart_clothesline.ino`, then upload.
4. Calibrate the load cell (`scale.set_scale(...)`) and adjust `DRY_TARGET_WEIGHT` for your laundry.
