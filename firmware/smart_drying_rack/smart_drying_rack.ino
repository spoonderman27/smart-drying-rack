/*
  Smart Drying Rack - NodeMCU ESP8266 + Blynk
  KP44302 IoT group project

  - rain sensor wet -> rack IN (even in manual mode)
  - rain forecast from the app (V10, V11) -> keep in / bring in
  - colder than the cold limit -> rack IN
  - clothes hung (weight >= hang weight) -> rack OUT
  - the load cell only feels the clothes when the rack is IN, so the weight is
    ignored while it is out. every V9 seconds the rack comes in, waits 5 s,
    weighs and goes back out (about 10 s in total)
  - no real drop (less than 2 g) for 2 checks = dry -> rack stays IN + alert
    eg 50, 45, 41, 38, 38, 38 = dry at the last 38
  - fan (auto) runs while wet clothes are inside (not during a weigh-in)
  - tare from the app (V12) if the empty rack doesn't show 0 g

  pins (NodeMCU)
    D1 LCD SCL      D5 HX711 SCK
    D2 LCD SDA      D6 HX711 DT
    D3 servo        D7 rain sensor DO (LOW = wet)
    D4 DHT22        D8 relay (fan). jumper on H or the board won't boot

  blynk
    V0 status (string)   V5 auto (0/1)          V10 forecast action (0/1/2)
    V1 weight (g)        V6 fan mode (0/1/2)    V11 rain expected (from app)
    V2 temp (C)          V7 camera link         V12 tare (app sends 1)
    V3 rack (1 = in)     V8 cold limit (C)      V13 hang weight (g)
    V4 humidity (%)      V9 check interval (s)
*/

#include "secrets.h"     // token + wifi password (don't share)

#define BLYNK_PRINT Serial

#include <ESP8266WiFi.h>
#include <BlynkSimpleEsp8266.h>
#include <Servo.h>
#include "HX711.h"
#include <Wire.h>
#include <LiquidCrystal_I2C.h>
#include <DHT.h>

// ---------------- PINS ----------------
const int SERVO_PIN = D3;
const int DHT_PIN   = D4;
const int HX711_SCK = D5;
const int HX711_DT  = D6;
const int RAIN_PIN  = D7;
const int RELAY_PIN = D8;

// ---------------- WEIGHT ----------------
const float SCALE_FACTOR  = 420.0;  // from our calibration
const float EMPTY_WEIGHT  = 5.0;    // below this = empty

// V13 from the app: min weight that counts as clothes
float hangWeight = 20;
const int MIN_HANG_G = 10;
const int MAX_HANG_G = 100;
const float MIN_DROP      = 2.0;    // the scale wobbles about 0.5 g, smaller = noise
const float ADDED_WEIGHT  = 5.0;    // heavier by this = more clothes added
const int   CHECKS_TO_DRY = 2;      // checks in a row with no drop = dry

// V9: seconds between checks (1800 = 30 min, 15 for the demo)
// not less than 15 s, one weigh-in already takes about 10 s
unsigned long checkSeconds = 1800;
const int MIN_CHECK_S = 15;
const int MAX_CHECK_S = 3600;

// ---------------- WEATHER, COLD, FAN ----------------
// V10: what to do when rain is expected
const int FORECAST_IGNORE   = 0;
const int FORECAST_KEEP_IN  = 1;    // don't send wet clothes out
const int FORECAST_BRING_IN = 2;    // bring the rack in now

// V8: cold limit, 0 = off. has to be 1 C warmer before it goes out again
float coldLimit = 0;
const float COLD_MARGIN = 1.0;

// V6 fan modes
const int FAN_AUTO = 0;
const int FAN_ON   = 1;
const int FAN_OFF  = 2;

// ---------------- TIMING ----------------
const unsigned long RAIN_START_MS = 2000;    // plate wet for 2 s  = rain
const unsigned long RAIN_STOP_MS  = 30000;   // plate dry for 30 s = rain over
const unsigned long SETTLE_MS     = 5000;    // let the scale settle after a bump
const unsigned long NEW_LOAD_MS   = 3000;    // must stay heavier for 3 s
const unsigned long FORECAST_MAX_AGE_MS = 30UL * 60UL * 1000UL;  // older forecast = ignored
const unsigned long BLYNK_REFRESH_MS = 60000;  // resend all readings once a minute

const int SERVO_IN  = 180;
const int SERVO_OUT = 0;
const int SERVO_STEP_DELAY = 15;   // ms per degree (180 x 15 ms = about 2.7 s)

// ---------------- OBJECTS ----------------
DHT dht(DHT_PIN, DHT22);
LiquidCrystal_I2C lcd(0x27, 16, 2);   // try 0x3F if the LCD stays blank
Servo swingArm;
HX711 scale;
BlynkTimer timer;

// ---------------- STATE ----------------
enum Clothes { NO_CLOTHES, DRYING, DRY };
Clothes clothes = NO_CLOTHES;

bool  autoMode     = true;
bool  isRaining    = false;
bool  isCold       = false;
bool  rainForecast = false;     // from the app (V11)
bool  isRetracted  = true;
bool  fanOn        = false;
int   fanMode      = FAN_AUTO;
int   forecastAction = FORECAST_IGNORE;
int   servoAngle   = SERVO_IN;
float weight       = 0;         // median of the last 3 readings
float shownWeight  = 0;         // last weight measured inside (LCD + app)
float temperature  = NAN;
float humidity     = NAN;

// Drying checks
float lastDropWeight = 0;       // weight at the last drop
int   steadyChecks   = 0;       // checks in a row with no drop
unsigned long lastCheck    = 0;
unsigned long heavierSince = 0; // 0 = not heavier than before
bool  needFreshStart = false;   // fan changed: take a new reference
bool  weightChecked  = false;   // send the checked weight to blynk
bool  weighing       = false;   // rack came in only to weigh

float readings[3] = { 0, 0, 0 };
int   readingSlot = 0;

unsigned long lastRackMove  = 0;
unsigned long scaleBumpedAt = 0;
unsigned long forecastAt    = 0; // when the app last sent the forecast

// last values sent to blynk (only send changes)
float  sentWeight = -999, sentTemp = -999, sentHum = -999;
String sentStatus = "";
unsigned long lastFullSend = 0;

// wifi first, then the hotspot (secrets.h)
const char* const wifiNames[]     = { WIFI_SSID, HOTSPOT_SSID };
const char* const wifiPasswords[] = { WIFI_PASS, HOTSPOT_PASS };
int wifiIndex = 0;

void updateOutputs();   // defined further down

// ---------------- WIFI ----------------
void startWifi() {
  Serial.print("Connecting to Wi-Fi: ");
  Serial.println(wifiNames[wifiIndex]);
  WiFi.begin(wifiNames[wifiIndex], wifiPasswords[wifiIndex]);
}

// every 20 s: not connected -> try the other network
void checkWifi() {
  if (WiFi.status() == WL_CONNECTED) return;
  if (strlen(HOTSPOT_SSID) == 0) return;   // only one network: keep trying it
  wifiIndex = 1 - wifiIndex;
  WiFi.disconnect();
  startWifi();
}

// ---------------- LCD ----------------

// print a whole row, spaces clear the old text
void lcdRow(uint8_t row, String text) {
  while (text.length() < 16) text += ' ';
  lcd.setCursor(0, row);
  lcd.print(text.substring(0, 16));
}

// 1 decimal under 100 g
String gramsText(float grams) {
  return String(grams, grams < 100 ? 1 : 0) + "g";
}

// pad with spaces so the columns line up
String padRight(String text, unsigned int width) {
  while (text.length() < width) text += ' ';
  return text;
}

// ---------------- RACK (servo) ----------------

// servo move or fan change shakes the reading, wait SETTLE_MS before using it
void scaleBumped() {
  scaleBumpedAt = millis();
}

// 1 degree at a time so the clothes don't fall off
void moveServoSmooth(int target) {
  int step = (target > servoAngle) ? 1 : -1;
  while (servoAngle != target) {
    servoAngle += step;
    swingArm.write(servoAngle);
    delay(SERVO_STEP_DELAY);
  }
}

void setRack(bool retract) {
  if (retract == isRetracted) return;          // already there
  moveServoSmooth(retract ? SERVO_IN : SERVO_OUT);
  isRetracted  = retract;
  lastRackMove = millis();
  scaleBumped();                               // the swing shakes the scale
  Serial.println(retract ? "Rack IN" : "Rack OUT");
  if (Blynk.connected()) {
    Blynk.virtualWrite(V3, isRetracted ? 1 : 0);   // keep the app in sync
  }
}

// ---------------- SENSORS ----------------

// debounce: reading has to stay the same for a while (splashes, half dry plate)
void checkRain() {
  static bool lastReading = false;
  static unsigned long changedAt = 0;

  bool wetNow = (digitalRead(RAIN_PIN) == LOW);
  if (wetNow != lastReading) {          // reading changed: restart the timer
    lastReading = wetNow;
    changedAt = millis();
  }

  unsigned long needed = wetNow ? RAIN_START_MS : RAIN_STOP_MS;
  if (wetNow != isRaining && millis() - changedAt >= needed) {
    isRaining = wetNow;
    Serial.println(isRaining ? "Rain started" : "Rain stopped");
    if (isRaining) {
      setRack(true);                    // rain safety, works in every mode
      if (Blynk.connected()) {
        Blynk.logEvent("rain_alert", "Rain detected! Rack retracted.");
      }
    }
    updateOutputs();
  }
}

// median of 3, ignores one bad reading (eg a hand on the rack)
float middleOf(float a, float b, float c) {
  if ((a <= b && b <= c) || (c <= b && b <= a)) return b;
  if ((b <= a && a <= c) || (c <= a && a <= b)) return a;
  return c;
}

void readWeight() {
  if (!scale.is_ready()) return;
  float grams = scale.get_units(3);     // average of 3 quick readings
  if (grams < 0) grams = 0;
  readings[readingSlot] = grams;
  readingSlot = (readingSlot + 1) % 3;
  weight = middleOf(readings[0], readings[1], readings[2]);
}

// 1 C gap so it doesn't keep moving at the limit
void checkCold() {
  if (coldLimit <= 0 || isnan(temperature)) {
    isCold = false;
  } else if (!isCold && temperature < coldLimit) {
    isCold = true;
    Serial.println("Getting cold");
  } else if (isCold && temperature >= coldLimit + COLD_MARGIN) {
    isCold = false;
    Serial.println("Warm again");
  }
}

// DHT22 every 2 s, keep the last good value if a read fails
void readClimate() {
  float h = dht.readHumidity();
  float t = dht.readTemperature();
  if (!isnan(h)) humidity = h;
  if (!isnan(t)) temperature = t;
  checkCold();
}

// app sends the forecast about every 10 min. older than 30 min = app
// closed or offline, so ignore it
bool rainExpected() {
  return rainForecast && millis() - forecastAt < FORECAST_MAX_AGE_MS;
}

// ---------------- CLOTHES ----------------

// new reference = weight now
void restartChecks() {
  lastDropWeight = weight;
  steadyChecks = 0;
  lastCheck = millis();
}

void clothesAreDry() {
  clothes = DRY;
  Serial.println("Clothes are dry");
  if (Blynk.connected()) {
    Blynk.logEvent("clothes_dry", autoMode ? "Clothes are dry! Rack stays inside." : "Clothes are dry!");
  }
}

// one check: compare the weight with the reference (last weight that dropped)
void checkDrying() {
  lastCheck = millis();
  weightChecked = true;

  if (weight > lastDropWeight + ADDED_WEIGHT) {
    Serial.println("More clothes added, starting again");
    restartChecks();
  } else if (lastDropWeight - weight >= MIN_DROP) {
    Serial.printf("Check: %.1f g -> %.1f g, still drying\n", lastDropWeight, weight);
    lastDropWeight = weight;
    steadyChecks = 0;
  } else {
    steadyChecks++;
    Serial.printf("Check: %.1f g, no drop (%d of %d)\n", weight, steadyChecks, CHECKS_TO_DRY);
    if (steadyChecks >= CHECKS_TO_DRY) clothesAreDry();
  }
}

// tare: current weight becomes 0 g (rack must be empty), takes about 1 s
void zeroScale() {
  lcdRow(0, "Zeroing scale...");
  scale.tare(10);
  for (int i = 0; i < 3; i++) readings[i] = 0;
  weight = 0;
  shownWeight = 0;
  clothes = NO_CLOTHES;
  heavierSince = 0;
  weighing = false;
  restartChecks();
  Serial.println("Scale zeroed");
  updateOutputs();
}

// every second, after readWeight()
// out at the side the weight goes into the pole, not the load cell,
// so the weight is only used when the rack is IN
void trackClothes() {
  unsigned long now = millis();

  // outside: ignore the weight. after one check interval out there, come in
  // to weigh (auto mode only)
  if (!isRetracted) {
    heavierSince = 0;
    if (clothes == DRYING && autoMode && now - lastRackMove >= checkSeconds * 1000UL) {
      Serial.println("Coming in to weigh");
      weighing = true;
      setRack(true);
    }
    return;
  }

  // inside: wait until the clothes stop swinging
  if (now - scaleBumpedAt < SETTLE_MS) return;
  shownWeight = weight;

  // fan changed: the airflow changes the reading, so new reference
  if (needFreshStart) {
    needFreshStart = false;
    weighing = false;
    restartChecks();
    return;
  }

  // empty, or clothes taken off
  if (weight < EMPTY_WEIGHT) {
    heavierSince = 0;
    weighing = false;
    if (clothes != NO_CLOTHES) {
      clothes = NO_CLOTHES;
      Serial.println("Rack is empty");
    }
    return;
  }

  // came in to weigh: check now. autoRackControl() then sends it back out,
  // or keeps it in if the clothes are dry
  if (weighing) {
    weighing = false;
    if (clothes == DRYING) checkDrying();
    return;
  }

  // heavier: clothes hung or more added. has to stay heavier for 3 s
  bool heavier = (clothes == NO_CLOTHES) ? (weight >= hangWeight)
                                         : (weight > lastDropWeight + ADDED_WEIGHT);
  if (heavier) {
    if (heavierSince == 0) heavierSince = now;
    if (now - heavierSince >= NEW_LOAD_MS) {
      heavierSince = 0;
      clothes = DRYING;
      restartChecks();
      Serial.print("Wet clothes on the rack: ");
      Serial.print(weight, 1);
      Serial.println(" g");
    }
    return;
  }
  heavierSince = 0;

  // lighter than the hang weight, not clothes
  if (clothes == NO_CLOTHES) return;

  // dry: if some clothes are taken off, follow the weight down
  if (clothes == DRY) {
    if (weight < lastDropWeight) lastDropWeight = weight;
    return;
  }

  // drying inside (rain, cold, keep in, manual): check once per interval
  if (now - lastCheck >= checkSeconds * 1000UL) checkDrying();
}

// ---------------- DECISIONS ----------------

// auto mode (rain is handled in checkRain)
void autoRackControl() {
  if (!autoMode || isRaining) return;               // manual, or rain already handled
  if (millis() - lastRackMove < SETTLE_MS) return;  // let the clothes stop swinging
  if (weighing) return;                             // came in to weigh, wait for it

  bool forecastBringIn = rainExpected() && forecastAction == FORECAST_BRING_IN;
  bool forecastKeepIn  = rainExpected() && forecastAction == FORECAST_KEEP_IN;

  if (forecastBringIn || isCold) {
    setRack(true);                       // rain on the way or too cold -> IN
  } else if (clothes == DRYING) {
    if (!forecastKeepIn) setRack(false); // wet -> OUT (unless keep in)
  } else {
    setRack(true);                       // dry or empty -> IN
  }
}

// fan auto = on while wet clothes are inside, but off during a weigh-in
void updateFan() {
  bool shouldRun;
  if (fanMode == FAN_ON) {
    shouldRun = true;
  } else if (fanMode == FAN_OFF) {
    shouldRun = false;
  } else {
    shouldRun = isRetracted && clothes == DRYING && !weighing;
  }

  if (shouldRun != fanOn) {
    fanOn = shouldRun;
    digitalWrite(RELAY_PIN, fanOn ? HIGH : LOW);
    scaleBumped();                       // airflow changes the reading
    needFreshStart = true;
    Serial.println(fanOn ? "Fan ON" : "Fan OFF");
  }
}

// status text for the LCD (16 chars max)
String statusText() {
  if (isRaining)              return "RAIN! Rack IN";
  if (!autoMode)              return isRetracted ? "Manual: Rack IN" : "Manual: Rack OUT";
  if (weighing)               return "Weighing clothes";
  if (clothes == NO_CLOTHES)  return "Rack empty";
  if (clothes == DRY)         return "Clothes dry";
  if (!isRetracted)           return "Drying outside";
  if (rainExpected() && forecastAction != FORECAST_IGNORE) return "Rain forecast";
  if (isCold)                 return "Cold: Rack IN";
  return "Drying inside";
}

// status for the app, eg "Drying outside | Steady 1/2"
String statusForApp() {
  String text = statusText();
  if (fanOn) text += " | Fan ON";
  if (clothes == DRYING) text += String(" | Steady ") + steadyChecks + "/" + CHECKS_TO_DRY;
  return text;
}

// row 0 status, row 1 weight + temp + FAN ON (eg "20.0g 29C FAN ON")
// outside it shows the weight from the last weigh-in
void showOnLcd() {
  String temp = isnan(temperature) ? String("--C") : String(temperature, 0) + "C";
  lcdRow(0, statusText());
  lcdRow(1, padRight(gramsText(shownWeight), 6) + padRight(temp, 4) + (fanOn ? "FAN ON" : ""));
}

// ---------------- BLYNK (only send changes) ----------------
void sendToBlynk(bool force) {
  if (!Blynk.connected()) return;
  if (millis() - lastFullSend >= BLYNK_REFRESH_MS) force = true;

  String status = statusForApp();
  bool s = force || status != sentStatus;
  // weight: send at every check, or if it changed 2 g or more
  bool w = force || weightChecked || fabs(shownWeight - sentWeight) >= 2.0;
  bool t = !isnan(temperature) && (force || fabs(temperature - sentTemp) >= 0.3);
  bool h = !isnan(humidity)    && (force || fabs(humidity - sentHum) >= 1.0);
  weightChecked = false;
  if (!(s || w || t || h)) return;

  Blynk.beginGroup();          // values sent together count as one message
  if (s) { Blynk.virtualWrite(V0, status);      sentStatus = status; }
  if (w) { Blynk.virtualWrite(V1, shownWeight); sentWeight = shownWeight; }
  if (t) { Blynk.virtualWrite(V2, temperature); sentTemp   = temperature; }
  if (h) { Blynk.virtualWrite(V4, humidity);    sentHum    = humidity; }
  Blynk.endGroup();

  if (force) lastFullSend = millis();
}

// update fan, LCD and blynk
void updateOutputs() {
  updateFan();
  showOnLcd();
  sendToBlynk(false);
}

// Runs every second
void everySecond() {
  readWeight();
  trackClothes();
  autoRackControl();
  updateOutputs();
}

// on (re)connect to blynk
BLYNK_CONNECTED() {
  Blynk.virtualWrite(V5, autoMode ? 1 : 0);
  Blynk.virtualWrite(V3, isRetracted ? 1 : 0);
  // get the saved settings. not V11, the saved forecast could be hours old
  Blynk.syncVirtual(V6, V8, V9, V10, V13);
  sendToBlynk(true);
}

// V3 rack in/out from the app -> manual mode
BLYNK_WRITE(V3) {
  bool wantIn = (param.asInt() == 1);
  autoMode = false;
  Blynk.virtualWrite(V5, 0);            // show Manual in the app

  if (!wantIn && isRaining) {
    Blynk.virtualWrite(V3, 1);          // refuse to go OUT in the rain
  } else {
    setRack(wantIn);
  }
  updateOutputs();
}

// V5 auto/manual
BLYNK_WRITE(V5) {
  autoMode = (param.asInt() == 1);
  updateOutputs();                      // auto takes over on the next second
}

// V6 fan: 0 auto, 1 on, 2 off
BLYNK_WRITE(V6) {
  fanMode = constrain(param.asInt(), FAN_AUTO, FAN_OFF);
  updateOutputs();
}

// V8 cold limit (C), 0 = off
BLYNK_WRITE(V8) {
  coldLimit = param.asFloat();
  checkCold();
  updateOutputs();
}

// V9 seconds between weight checks (15 - 3600)
BLYNK_WRITE(V9) {
  int seconds = param.asInt();
  if (seconds < MIN_CHECK_S) seconds = MIN_CHECK_S;
  if (seconds > MAX_CHECK_S) seconds = MAX_CHECK_S;
  checkSeconds = seconds;
  Serial.print("Weight check every ");
  Serial.print(checkSeconds);
  Serial.println(" s");
}

// V10 forecast: 0 nothing, 1 keep in, 2 bring in
BLYNK_WRITE(V10) {
  forecastAction = constrain(param.asInt(), FORECAST_IGNORE, FORECAST_BRING_IN);
  updateOutputs();
}

// V11 rain expected, from the app
BLYNK_WRITE(V11) {
  rainForecast = (param.asInt() == 1);
  forecastAt = millis();
  Serial.println(rainForecast ? "Forecast: rain expected" : "Forecast: no rain");
  updateOutputs();
}

// V12 tare, app sends 1 (set back to 0 after, like a push button)
BLYNK_WRITE(V12) {
  if (param.asInt() != 1) return;
  zeroScale();
  Blynk.virtualWrite(V12, 0);
}

// V13 hang weight (g)
BLYNK_WRITE(V13) {
  int grams = param.asInt();
  if (grams < MIN_HANG_G) grams = MIN_HANG_G;
  if (grams > MAX_HANG_G) grams = MAX_HANG_G;
  hangWeight = grams;
  Serial.print("Clothes count from ");
  Serial.print(grams);
  Serial.println(" g");
}

// ---------------- SETUP / LOOP ----------------
void setup() {
  Serial.begin(115200);
  delay(500);                           // let the power settle before the LCD starts

  pinMode(RAIN_PIN, INPUT_PULLUP);
  pinMode(RELAY_PIN, OUTPUT);
  digitalWrite(RELAY_PIN, LOW);         // fan off at start

  Wire.begin(D2, D1);                   // SDA = D2, SCL = D1
  lcd.init();
  lcd.backlight();
  lcdRow(0, "System starting");

  dht.begin();

  swingArm.write(servoAngle);           // set the position first to avoid a jerk
  swingArm.attach(SERVO_PIN);
  // if it doesn't swing far enough: swingArm.attach(SERVO_PIN, 500, 2400);

  lcdRow(1, "Taring scale...");         // the rack must be empty at power-on
  scale.begin(HX711_DT, HX711_SCK);
  scale.set_scale(SCALE_FACTOR);
  scale.tare();

  // not using Blynk.begin(), it blocks without wifi and the rain safety would stop
  WiFi.mode(WIFI_STA);
  WiFi.persistent(false);               // don't rewrite Wi-Fi details to flash every boot
  startWifi();
  Blynk.config(BLYNK_AUTH_TOKEN);

  timer.setInterval(1000L, everySecond);
  timer.setInterval(2000L, readClimate);
  timer.setInterval(20000L, checkWifi);

  lcd.clear();
  everySecond();
}

void loop() {
  if (WiFi.status() == WL_CONNECTED) {
    Blynk.run();                        // talk to Blynk only when Wi-Fi is up
  }
  timer.run();                          // local control always runs, even offline
  checkRain();                          // checked every loop for a fast response
}
