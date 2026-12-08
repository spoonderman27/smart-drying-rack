// copy this file to secrets.h (same folder) and put in your own values.
// secrets.h is in .gitignore, so it never goes to github
#pragma once

// blynk console > templates > your template > info
#define BLYNK_TEMPLATE_ID   "YOUR_TEMPLATE_ID"
#define BLYNK_TEMPLATE_NAME "Smart Drying Rack"
// blynk console > devices > your device > device info
#define BLYNK_AUTH_TOKEN    "YOUR_BLYNK_TOKEN"

// main wifi. 2.4 GHz only, the NodeMCU can't see 5 GHz
#define WIFI_SSID "YOUR_WIFI_NAME"
#define WIFI_PASS "YOUR_WIFI_PASSWORD"

// second network, eg a phone hotspot for the demo. leave "" if not used
#define HOTSPOT_SSID ""
#define HOTSPOT_PASS ""
