/*
  Smart Drying Rack - camera (AI Thinker ESP32-CAM)
  stream:    http://<camera-ip>:81/stream  (MJPEG, used by the app)
  test page: http://<camera-ip>/
  after joining wifi it sends the stream link to blynk V7, so the app
  doesn't need the IP typed in

  board: AI Thinker ESP32-CAM
  power: its own 5 V 2 A supply, not shared with the servo/fan (it keeps resetting)
*/

#include "secrets.h"

#include "esp_camera.h"
#include "esp_http_server.h"
#include <WiFi.h>
#include <WiFiMulti.h>
#include <WiFiClientSecure.h>
#include <HTTPClient.h>

// AI Thinker ESP32-CAM camera pins
#define PWDN_GPIO_NUM   32
#define RESET_GPIO_NUM  -1
#define XCLK_GPIO_NUM    0
#define SIOD_GPIO_NUM   26
#define SIOC_GPIO_NUM   27
#define Y9_GPIO_NUM     35
#define Y8_GPIO_NUM     34
#define Y7_GPIO_NUM     39
#define Y6_GPIO_NUM     36
#define Y5_GPIO_NUM     21
#define Y4_GPIO_NUM     19
#define Y3_GPIO_NUM     18
#define Y2_GPIO_NUM      5
#define VSYNC_GPIO_NUM  25
#define HREF_GPIO_NUM   23
#define PCLK_GPIO_NUM   22
#define FLASH_LED_PIN    4

// MJPEG = jpegs one after another, split by this boundary
#define PART_BOUNDARY "123456789000000000000987654321"
static const char *STREAM_TYPE = "multipart/x-mixed-replace;boundary=" PART_BOUNDARY;
static const char *STREAM_BOUNDARY = "\r\n--" PART_BOUNDARY "\r\n";
static const char *STREAM_PART = "Content-Type: image/jpeg\r\nContent-Length: %u\r\n\r\n";

WiFiMulti wifiMulti;
httpd_handle_t pageServer = NULL;
httpd_handle_t streamServer = NULL;

String streamUrl = "";
bool linkSent = false;            // blynk has the current link
unsigned long nextSendTry = 0;
unsigned long lastCheck = 0;

// ---------------- CAMERA ----------------
bool startCamera() {
  camera_config_t config = {};
  config.ledc_channel = LEDC_CHANNEL_0;
  config.ledc_timer = LEDC_TIMER_0;
  config.pin_d0 = Y2_GPIO_NUM;
  config.pin_d1 = Y3_GPIO_NUM;
  config.pin_d2 = Y4_GPIO_NUM;
  config.pin_d3 = Y5_GPIO_NUM;
  config.pin_d4 = Y6_GPIO_NUM;
  config.pin_d5 = Y7_GPIO_NUM;
  config.pin_d6 = Y8_GPIO_NUM;
  config.pin_d7 = Y9_GPIO_NUM;
  config.pin_xclk = XCLK_GPIO_NUM;
  config.pin_pclk = PCLK_GPIO_NUM;
  config.pin_vsync = VSYNC_GPIO_NUM;
  config.pin_href = HREF_GPIO_NUM;
  config.pin_sccb_sda = SIOD_GPIO_NUM;
  config.pin_sccb_scl = SIOC_GPIO_NUM;
  config.pin_pwdn = PWDN_GPIO_NUM;
  config.pin_reset = RESET_GPIO_NUM;
  config.xclk_freq_hz = 20000000;
  config.pixel_format = PIXFORMAT_JPEG;

  config.frame_size = FRAMESIZE_VGA;    // 640x480, use FRAMESIZE_QVGA if it lags
  config.jpeg_quality = 12;             // 10-63: lower = sharper but bigger
  config.fb_count = 2;
  config.fb_location = CAMERA_FB_IN_PSRAM;
  config.grab_mode = CAMERA_GRAB_LATEST;

  if (!psramFound()) {                  // no PSRAM -> smaller frames
    config.frame_size = FRAMESIZE_QVGA;
    config.fb_count = 1;
    config.fb_location = CAMERA_FB_IN_DRAM;
    config.grab_mode = CAMERA_GRAB_WHEN_EMPTY;
  }

  esp_err_t err = esp_camera_init(&config);
  if (err != ESP_OK) {
    Serial.printf("Camera start failed (0x%x). Check the ribbon cable.\n", err);
    return false;
  }

  // picture upside down / mirrored? uncomment these
  // sensor_t *sensor = esp_camera_sensor_get();
  // sensor->set_vflip(sensor, 1);
  // sensor->set_hmirror(sensor, 1);

  return true;
}

// ---------------- WEB SERVERS ----------------

// port 81: live stream, keeps sending frames until the viewer leaves
esp_err_t streamHandler(httpd_req_t *req) {
  esp_err_t res = httpd_resp_set_type(req, STREAM_TYPE);
  if (res != ESP_OK) return res;
  httpd_resp_set_hdr(req, "Access-Control-Allow-Origin", "*");

  char partHeader[64];
  while (true) {
    camera_fb_t *fb = esp_camera_fb_get();
    if (!fb) {
      Serial.println("Camera capture failed");
      res = ESP_FAIL;
      break;
    }

    size_t headerLength = snprintf(partHeader, sizeof(partHeader), STREAM_PART, fb->len);
    res = httpd_resp_send_chunk(req, STREAM_BOUNDARY, strlen(STREAM_BOUNDARY));
    if (res == ESP_OK) res = httpd_resp_send_chunk(req, partHeader, headerLength);
    if (res == ESP_OK) res = httpd_resp_send_chunk(req, (const char *)fb->buf, fb->len);
    esp_camera_fb_return(fb);

    if (res != ESP_OK) break;           // viewer closed the stream
  }
  return res;
}

// port 80: test page
esp_err_t pageHandler(httpd_req_t *req) {
  String html;
  html += "<!doctype html><html><head>";
  html += "<meta name='viewport' content='width=device-width'>";
  html += "<title>Drying rack camera</title></head>";
  html += "<body style='margin:0;background:#17212b;color:#fff;font-family:sans-serif'>";
  html += "<p style='padding:8px'>Stream link: " + streamUrl + "</p>";
  html += "<img src='" + streamUrl + "' style='width:100%'>";
  html += "</body></html>";

  httpd_resp_set_type(req, "text/html");
  return httpd_resp_send(req, html.c_str(), html.length());
}

void startServers() {
  httpd_config_t config = HTTPD_DEFAULT_CONFIG();

  httpd_uri_t pageUri = {};
  pageUri.uri = "/";
  pageUri.method = HTTP_GET;
  pageUri.handler = pageHandler;
  pageUri.user_ctx = NULL;

  httpd_uri_t streamUri = {};
  streamUri.uri = "/stream";
  streamUri.method = HTTP_GET;
  streamUri.handler = streamHandler;
  streamUri.user_ctx = NULL;

  config.server_port = 80;
  if (httpd_start(&pageServer, &config) == ESP_OK) {
    httpd_register_uri_handler(pageServer, &pageUri);
  }

  // separate server for the stream so the test page still works while streaming
  config.server_port = 81;
  config.ctrl_port += 1;
  if (httpd_start(&streamServer, &config) == ESP_OK) {
    httpd_register_uri_handler(streamServer, &streamUri);
  }
}

// stream link from the current IP, true if it changed
bool updateStreamUrl() {
  String url = String("http://") + WiFi.localIP().toString() + ":81/stream";
  if (url == streamUrl) return false;

  streamUrl = url;
  Serial.print("Stream: ");
  Serial.println(streamUrl);
  Serial.print("Test page: http://");
  Serial.println(WiFi.localIP());
  return true;
}

// ---------------- BLYNK (stream link -> V7) ----------------
bool sendLinkToBlynk() {
  // HTTPS API with the same token, doesn't kick the NodeMCU off
  String link = streamUrl;
  link.replace(":", "%3A");
  link.replace("/", "%2F");
  String url = String("https://") + BLYNK_SERVER +
               "/external/api/update?token=" + BLYNK_AUTH_TOKEN + "&v7=" + link;

  WiFiClientSecure client;
  client.setInsecure();                 // skip certificate check (prototype)

  HTTPClient http;
  http.setFollowRedirects(HTTPC_FORCE_FOLLOW_REDIRECTS);   // wrong region = redirect
  if (!http.begin(client, url)) {
    Serial.println("Blynk: could not start the request");
    return false;
  }
  int code = http.GET();
  http.end();

  if (code == 200) {
    Serial.println("Blynk: camera link saved to V7");
    return true;
  }
  Serial.printf("Blynk: failed (HTTP %d). Check BLYNK_SERVER and the token.\n", code);
  return false;
}

// ---------------- SETUP / LOOP ----------------
void setup() {
  Serial.begin(115200);
  Serial.println();

  pinMode(FLASH_LED_PIN, OUTPUT);
  digitalWrite(FLASH_LED_PIN, LOW);     // flash LED off

  if (!startCamera()) {
    Serial.println("Restarting in 5 s...");
    delay(5000);
    ESP.restart();
  }

  WiFi.mode(WIFI_STA);
  wifiMulti.addAP(WIFI_SSID, WIFI_PASS);
  if (strlen(HOTSPOT_SSID) > 0) {
    wifiMulti.addAP(HOTSPOT_SSID, HOTSPOT_PASS);
  }

  Serial.print("Connecting to Wi-Fi");
  while (wifiMulti.run() != WL_CONNECTED) {
    Serial.print('.');
    delay(500);
  }
  WiFi.setSleep(false);                 // smoother stream
  Serial.println();
  Serial.print("Connected to ");
  Serial.println(WiFi.SSID());

  updateStreamUrl();
  startServers();
  Serial.println("Camera ready");
}

void loop() {
  // every 5 s: reconnect wifi, resend the link if the IP changed or it failed
  if (millis() - lastCheck < 5000) return;
  lastCheck = millis();

  if (wifiMulti.run() != WL_CONNECTED) {
    Serial.println("Wi-Fi lost, reconnecting...");
    return;
  }

  if (updateStreamUrl()) {              // new IP (eg switched network)
    linkSent = false;
    nextSendTry = 0;
  }

  if (!linkSent && millis() >= nextSendTry) {
    linkSent = sendLinkToBlynk();
    nextSendTry = millis() + 30000;     // try again in 30 s if it failed
  }
}
