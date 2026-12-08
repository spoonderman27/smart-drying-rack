// blynk, camera and weather settings
// don't put the real token on github or in report screenshots

// server for our region (shown at the bottom right of blynk console)
const blynkServer = 'sgp1.blynk.cloud';

// blynk console > device > device info > auth token
const blynkToken = 'YOUR_BLYNK_TOKEN';

// only used until the camera sends its link (V7)
const defaultCameraUrl = 'http://192.168.1.200:81/stream';

// each request = 1 blynk message, don't make these too short
const refreshInterval = Duration(seconds: 5);
const onlineCheckInterval = Duration(seconds: 30);

// open-meteo weather (free, no api key). location = UMS, Kota Kinabalu
const weatherPlace = 'Kota Kinabalu';
const weatherLatitude = 6.03;
const weatherLongitude = 116.12;

// rain chance (%) that counts as rain expected
const rainChanceLimit = 60;
const rainLookAheadHours = 3;

// board ignores a forecast older than 30 min, so check more often
const weatherRefreshInterval = Duration(minutes: 10);
