/*
  HX711 test for the drying rack
  - prints the scale reading twice a second
  - open Serial Monitor at 115200
  - same pins as the rack: DT = D6, SCK = D5
  - keep the rack empty and don't touch it, the change should stay
    within about 2 g. then wiggle one wire at a time
  - after testing, upload smart_drying_rack.ino again
*/

#include "HX711.h"

const float SCALE_FACTOR = 420.0;   // same as the rack code

HX711 scale;
long startRaw = 0;
bool haveStart = false;

void setup() {
  Serial.begin(115200);
  delay(500);
  scale.begin(D6, D5);
  Serial.println();
  Serial.println("HX711 test. Keep the rack empty and don't touch it.");
}

void loop() {
  if (!scale.wait_ready_timeout(1000)) {
    Serial.println("NO ANSWER from HX711 -> check VCC (3V3), GND, DT (D6), SCK (D5)");
    return;
  }

  long raw = scale.read();

  if (!haveStart) {
    startRaw = raw;
    haveStart = true;
  }

  Serial.print("raw ");
  Serial.print(raw);
  Serial.print("   change ");
  Serial.print((raw - startRaw) / SCALE_FACTOR, 1);
  Serial.print(" g");

  if (raw >= 8388000 || raw <= -8388000) {
    Serial.print("   <- MAXED OUT: load cell wires (E+ E- A- A+) not connected");
  } else if (raw == 0 || raw == -1) {
    Serial.print("   <- looks like a DT / SCK problem");
  }
  Serial.println();

  delay(500);
}
