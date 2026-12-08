// copy this file to secrets.h (same folder) and put in your own values.
// secrets.h is in .gitignore, so it never goes to github
#pragma once

// same wifi as the NodeMCU (2.4 GHz). the phone with the app must be on
// this network too to see the video
#define WIFI_SSID "YOUR_WIFI_NAME"
#define WIFI_PASS "YOUR_WIFI_PASSWORD"

// second network, eg a phone hotspot for the demo. leave "" if not used
#define HOTSPOT_SSID ""
#define HOTSPOT_PASS ""

// same token as the NodeMCU. server = your region, shown at the bottom
// right of blynk console
#define BLYNK_SERVER     "sgp1.blynk.cloud"
#define BLYNK_AUTH_TOKEN "YOUR_BLYNK_TOKEN"
