// --- BLYNK CREDENTIALS ---
#define BLYNK_TEMPLATE_ID "TMPL6zvB1kqa3"
#define BLYNK_TEMPLATE_NAME "smart drying rack with hx711"
#define BLYNK_AUTH_TOKEN "YOUR_BLYNK_AUTH_TOKEN"

#define BLYNK_PRINT Serial 

#include <ESP8266WiFi.h>
#include <BlynkSimpleEsp8266.h>
#include <Servo.h>
#include "HX711.h"
#include <Wire.h>
#include <LiquidCrystal_I2C.h>

// --- WI-FI CREDENTIALS ---
char ssid[] = "YOUR_WIFI_SSID";
char pass[] = "YOUR_WIFI_PASSWORD";

// --- NodeMCU PIN DEFINITIONS ---
const int servoPin = D3;
const int rainSensorPin = D7; 
const int LOADCELL_DOUT_PIN = D6;
const int LOADCELL_SCK_PIN = D5;
const int buzzerPin = D0;

// LCD uses address 0x27. If it still fails, change this to 0x3F.
LiquidCrystal_I2C lcd(0x27, 16, 2); 

const float DRY_TARGET_WEIGHT = 5.0; 

Servo swingArm;
HX711 scale;

bool isRaining = false;
bool isRetracted = false; 
unsigned long lastWeightCheck = 0; 

// --- BLYNK MANUAL OVERRIDE (V3 Button) ---
BLYNK_WRITE(V3) {
  int value = param.asInt();
  
  if (value == 1) {
    swingArm.write(180); // Maximum retracted angle
    isRetracted = true;
    lcd.setCursor(0, 0);
    lcd.print("Mode: Manual IN ");
  } else {
    swingArm.write(0);  // Maximum deployed angle
    isRetracted = false;
    isRaining = false; 
    lcd.setCursor(0, 0);
    lcd.print("Mode: Manual OUT");
  }
}

// Simple beep function
void beep(int times, int duration) {
  for (int i = 0; i < times; i++) {
    digitalWrite(buzzerPin, HIGH);
    delay(duration);
    digitalWrite(buzzerPin, LOW);
    delay(duration);
  }
}

void setup() {
  Serial.begin(115200);
  delay(500); // Give power time to stabilize before starting LCD

  // Explicitly map I2C pins: SDA = D2, SCL = D1
  Wire.begin(D2, D1); 
  
  lcd.init();
  lcd.backlight();
  lcd.setCursor(0, 0);
  lcd.print("System Starting");

  swingArm.attach(servoPin); 
  swingArm.write(180); // Start fully retracted (IN) since rack is empty
  isRetracted = true;
  
  pinMode(buzzerPin, OUTPUT);
  digitalWrite(buzzerPin, LOW);
  pinMode(rainSensorPin, INPUT);
  
  lcd.setCursor(0, 1);
  lcd.print("Taring Scale... ");
  scale.begin(LOADCELL_DOUT_PIN, LOADCELL_SCK_PIN);
  scale.set_scale(420.0); 
  scale.tare(); 
  
  lcd.setCursor(0, 1);
  lcd.print("Connecting WiFi.");
  Blynk.begin(BLYNK_AUTH_TOKEN, ssid, pass);
  
  lcd.clear();
  lcd.print("WiFi Connected!");
  beep(2, 100); 
  delay(1000);
  lcd.clear();
  
  Blynk.virtualWrite(V0, "Sunny");
  Blynk.virtualWrite(V2, "Drying in Sun...");
  Blynk.virtualWrite(V3, 0);
  
  // --- Push Camera URL to Blynk App Video Widget (V7) ---
  Blynk.virtualWrite(V7, "http://192.168.1.200:81/stream"); 
}

void loop() {
  Blynk.run();

  // --- 1. Rain Sensor Override ---
  bool currentRainState = (digitalRead(rainSensorPin) == LOW);
  
  if (currentRainState != isRaining) {
    isRaining = currentRainState;
    
    if (isRaining) {
      beep(3, 300); 
      swingArm.write(180); // Maximum retracted angle
      isRetracted = true;
      Blynk.virtualWrite(V0, "Raining! Retracted");
      Blynk.virtualWrite(V3, 1);
      lcd.setCursor(0, 0);
      lcd.print("RAIN DETECTED!  ");
    } else {
      Blynk.virtualWrite(V0, "Sunny");
      lcd.setCursor(0, 0);
      lcd.print("Weather: Sunny  ");
      delay(500);
    }
  }

  // --- 2. Live Monitoring Loop (Every 1s) ---
  if (millis() - lastWeightCheck > 1000) {
    lastWeightCheck = millis();
    
    if (scale.is_ready()) {
      float currentWeight = scale.get_units(3);
      if (currentWeight < 0.0) currentWeight = 0.0;
      
      Blynk.virtualWrite(V1, currentWeight);
      
      lcd.setCursor(0, 1);
      lcd.print("Wt: ");
      lcd.print(currentWeight, 1);
      lcd.print("g           "); 

      if (!isRaining) {
        if (currentWeight > DRY_TARGET_WEIGHT) {
          if (isRetracted) {
            swingArm.write(0); // Maximum deployed angle
            isRetracted = false;
            Blynk.virtualWrite(V2, "Drying in Sun...");
            Blynk.virtualWrite(V3, 0);
            lcd.setCursor(0, 0);
            lcd.print("Status: Drying  ");
          }
        } else {
          if (!isRetracted) {
            beep(1, 1000); 
            swingArm.write(180); // Maximum retracted angle
            isRetracted = true;
            Blynk.virtualWrite(V2, "100% Dry! Retracted");
            Blynk.virtualWrite(V3, 1);
            lcd.setCursor(0, 0);
            lcd.print("Status: 100% Dry");
          }
        }
      }
    }
  }
}