# Smart Drying Rack

🎬 **Parody pitch video:** https://youtu.be/y8apv_y2KTk

An IoT clothes drying rack. It swings the clothes out to the sun, brings them
back in when it rains, and weighs them to know when they are dry.

Group project for KP44302 Internet of Things, Universiti Malaysia Sabah.

![System architecture](docs/architecture.png)

## What it does

- Swings the rack out to the sun when wet clothes are hung (SG90 servo).
- Brings it in within about 5 seconds when the rain sensor gets wet, and
  sends a phone alert.
- Can also bring it in early when the forecast says rain is coming in the
  next 3 hours (Open-Meteo).
- Weighs the clothes (load cell + HX711) and decides by itself when they are
  dry. Then the rack stays inside and sends a "Clothes are dry!" alert.
- Runs a fan to keep drying the clothes when they have to stay inside.
- Shows everything on a 16x2 LCD and in a Flutter phone app, with live video
  from an ESP32-CAM.

## How it knows the clothes are dry

The load cell only feels the clothes when the rack is inside. So while the
clothes dry outside, the rack comes in at every check, waits 5 seconds for
the clothes to stop swinging, weighs them and goes back out. One weigh-in
takes about 10 seconds.

When the weight has not dropped by at least 2 g for 2 checks in a row, the
clothes are dry and the rack stays inside.

| Check | Weight  | Result                                  |
|-------|---------|-----------------------------------------|
| start | 50 g    | clothes hung, rack goes out             |
| 1     | 45 g    | still drying                            |
| 2     | 41 g    | still drying                            |
| 3     | 38 g    | still drying                            |
| 4     | 38 g    | no real drop (1 of 2)                   |
| 5     | 37.6 g  | no real drop (2 of 2): dry, rack stays in |

The time between checks is set in the app: 15 s or 30 s for a demo, 30 min
for real clothes.

![Decision flow](docs/flowchart.png)

## Parts

| Part              | Job                                  |
|-------------------|--------------------------------------|
| NodeMCU ESP8266   | main controller, makes every decision |
| Load cell + HX711 | weighs the clothes                   |
| Rain sensor       | detects rain (digital output, LOW = wet) |
| DHT22             | temperature and humidity             |
| SG90 servo        | swings the rack arm                  |
| Relay + 5 V fan   | dries the clothes inside             |
| 16x2 I2C LCD      | shows the status on the rack         |
| ESP32-CAM         | live video for the app               |

## Wiring (NodeMCU)

![Wiring diagram](docs/wiring.png)

In the picture, every 5V and GND tag joins the breadboard's red (+) and
blue (−) rails, and every 3.3V tag joins the NodeMCU 3V pin.

| Part           | Part pins                  | Connected to                  |
|----------------|----------------------------|-------------------------------|
| HX711          | VCC, GND, DT, SCK          | 3V3, G, D6, D5                |
| Load cell      | red, black, white, green   | HX711 E+, E-, A-, A+          |
| Rain sensor    | DO, VCC, GND               | D7, 3V3, G                    |
| DHT22          | DATA, VCC, GND             | D4, 3V3, G                    |
| SG90 servo     | signal, +, -               | D3, VIN (5 V), G              |
| Relay module   | IN, VCC, GND (jumper on H) | D8, VIN, G                    |
| Fan            | +, -                       | 5 V through relay COM and NO, G |
| 16x2 LCD (I2C) | SDA, SCL, VCC, GND         | D2, D1, VIN, G                |
| ESP32-CAM      | 5V, GND                    | VIN (5 V), G                  |

All grounds are connected together. The NodeMCU, servo, relay, fan, LCD and
ESP32-CAM all share one 5 V adapter of at least 2 A on VIN.

## Folders

| Folder                       | What's inside                                  |
|------------------------------|------------------------------------------------|
| `firmware/smart_drying_rack` | NodeMCU code (the rack)                        |
| `firmware/smart_rack_camera` | ESP32-CAM code (live video)                    |
| `firmware/hx711_test`        | small sketch to test the load cell wiring      |
| `drying_rack_app`            | Flutter app for Android                        |
| `docs`                       | diagrams                                       |

## Setup

### 1. Blynk

1. In Blynk Console, make a template with datastreams V0 to V13. The list is
   in [drying_rack_app/README.md](drying_rack_app/README.md#blynk-datastreams).
   Blynk cuts off values outside a datastream's min and max, so set ranges
   that fit (for example V9 needs 15 to 3600).
2. Add two events, `rain_alert` and `clothes_dry`, and turn on push
   notifications for both.
3. Make a device from the template and copy its auth token.

### 2. Boards

1. Install the Arduino IDE with the ESP8266 and ESP32 board packages.
2. Install the libraries: Blynk, HX711 (bogde), LiquidCrystal_I2C and the
   Adafruit DHT sensor library.
3. In each firmware folder, copy `secrets.example.h` to `secrets.h` and fill
   in your Wi-Fi and Blynk details. `secrets.h` is in `.gitignore`, so it
   stays on your computer.
4. Upload `smart_drying_rack` with the board set to
   **NodeMCU 1.0 (ESP-12E Module)**, and `smart_rack_camera` with
   **AI Thinker ESP32-CAM**.
5. Switch on with the rack empty, because the scale sets itself to 0 g at
   the start. If the weight is wrong, hang a known weight and change
   `SCALE_FACTOR` in the code.

### 3. App

See [drying_rack_app/README.md](drying_rack_app/README.md). The Blynk token
in `lib/config.dart` is a placeholder; put your own token there.

## Notes

- Both boards and the phone use 2.4 GHz Wi-Fi. The camera view only works
  when the phone is on the same network as the ESP32-CAM.
- The rain sensor works even when the Wi-Fi or Blynk is down, because the
  NodeMCU makes the decisions itself.
