// blynk pins:
// v0 status     v1 weight (g)    v2 temp (C)     v3 rack (1 = in)
// v4 humidity   v5 auto (1 = on) v6 fan mode     v7 camera link
// v8 cold limit (0 = off)   v9 check interval (s)
// v10 forecast action       v13 hang weight (g)
// v11 (rain expected) and v12 (tare) are only written by the app

enum RackPhase {
  noData,
  raining,
  forecast,
  cold,
  drying,
  dry,
  empty,
  manual,
  weighing,
  rackIn,
}

// same order as the board: 0 auto, 1 on, 2 off
enum FanMode { auto, on, off }

// same order as the board: 0 ignore, 1 keep in, 2 bring in
enum ForecastAction { ignore, keepIn, bringIn }

class RackStatus {
  const RackStatus({
    required this.statusText,
    this.fanOn = false,
    this.steadyChecks,
    this.checksToDry,
    this.weight,
    this.temperature,
    this.humidity,
    this.rackIn,
    this.autoMode,
    this.fanMode,
    this.cameraUrl,
    this.coldLimit,
    this.checkSeconds,
    this.forecastAction,
    this.hangWeight,
  });

  factory RackStatus.fromBlynk(Map<String, dynamic> values) {
    // eg "RAIN! Rack IN | Fan ON | Steady 1/2"
    final parts = (_asText(values['v0']) ?? '')
        .split('|')
        .map((part) => part.trim())
        .toList();

    int? steady;
    int? needed;
    for (final part in parts.skip(1)) {
      if (!part.startsWith('Steady ')) continue;
      final numbers = part.substring('Steady '.length).split('/');
      if (numbers.length == 2) {
        steady = int.tryParse(numbers[0]);
        needed = int.tryParse(numbers[1]);
      }
    }

    return RackStatus(
      statusText: parts.first,
      fanOn: parts.contains('Fan ON'),
      steadyChecks: steady,
      checksToDry: needed,
      weight: _asNumber(values['v1']),
      temperature: _asNumber(values['v2']),
      rackIn: _asSwitch(values['v3']),
      humidity: _asNumber(values['v4']),
      autoMode: _asSwitch(values['v5']),
      fanMode: _asChoice(values['v6'], FanMode.values),
      cameraUrl: _asLink(values['v7']),
      coldLimit: _asNumber(values['v8']),
      checkSeconds: _asNumber(values['v9'])?.round(),
      forecastAction: _asChoice(values['v10'], ForecastAction.values),
      hangWeight: _asNumber(values['v13']),
    );
  }

  final String statusText;
  final bool fanOn;

  // only while drying: checks with no drop, and how many are needed
  final int? steadyChecks;
  final int? checksToDry;

  final double? weight;
  final double? temperature;
  final double? humidity;
  final bool? rackIn;
  final bool? autoMode;
  final FanMode? fanMode;
  final String? cameraUrl;
  final double? coldLimit;
  final int? checkSeconds;
  final ForecastAction? forecastAction;
  final double? hangWeight;

  bool get isRaining => statusText.startsWith('RAIN');

  // board is still checking the weight
  bool get isDrying => steadyChecks != null;

  RackPhase get phase {
    final text = statusText;
    if (text.isEmpty) return RackPhase.noData;
    if (isRaining) return RackPhase.raining;
    if (text.startsWith('Manual')) return RackPhase.manual;
    if (text.startsWith('Weighing')) return RackPhase.weighing;
    if (text.startsWith('Rain forecast')) return RackPhase.forecast;
    if (text.startsWith('Cold')) return RackPhase.cold;
    if (text.startsWith('Drying outside')) return RackPhase.drying;
    if (text.startsWith('Clothes dry')) return RackPhase.dry;
    if (text.startsWith('Rack empty')) return RackPhase.empty;
    // eg "Drying inside"
    return RackPhase.rackIn;
  }

  // if v3 isn't there yet, use the status text
  bool get isOut {
    final inside = rackIn;
    if (inside == null) return phase == RackPhase.drying;
    return !inside;
  }

  RackStatus copyWith({
    bool? rackIn,
    bool? autoMode,
    FanMode? fanMode,
    double? coldLimit,
    int? checkSeconds,
    ForecastAction? forecastAction,
    double? hangWeight,
  }) {
    return RackStatus(
      statusText: statusText,
      fanOn: fanOn,
      steadyChecks: steadyChecks,
      checksToDry: checksToDry,
      weight: weight,
      temperature: temperature,
      humidity: humidity,
      rackIn: rackIn ?? this.rackIn,
      autoMode: autoMode ?? this.autoMode,
      fanMode: fanMode ?? this.fanMode,
      cameraUrl: cameraUrl,
      coldLimit: coldLimit ?? this.coldLimit,
      checkSeconds: checkSeconds ?? this.checkSeconds,
      forecastAction: forecastAction ?? this.forecastAction,
      hangWeight: hangWeight ?? this.hangWeight,
    );
  }
}

// 15 -> "15 s", 600 -> "10 min", 3600 -> "1 h"
String checkIntervalText(int seconds) {
  if (seconds > 0 && seconds % 3600 == 0) return '${seconds ~/ 3600} h';
  if (seconds > 0 && seconds % 60 == 0) return '${seconds ~/ 60} min';
  return '$seconds s';
}

// blynk can send a number, text or a list
Object? _firstValue(Object? value) {
  if (value is List) return value.isEmpty ? null : value.first;
  return value;
}

String? _asText(Object? value) {
  final text = _firstValue(value)?.toString().trim();
  if (text == null || text.isEmpty) return null;
  return text;
}

double? _asNumber(Object? value) {
  final raw = _firstValue(value);
  if (raw is num) return raw.toDouble();
  if (raw is String) return double.tryParse(raw.trim());
  return null;
}

String? _asLink(Object? value) {
  final text = _asText(value);
  if (text == null || !text.startsWith('http')) return null;
  return text;
}

bool? _asSwitch(Object? value) {
  final number = _asNumber(value);
  if (number == null) return null;
  return number >= 0.5;
}

// 0/1/2 from the board -> enum value
T? _asChoice<T>(Object? value, List<T> choices) {
  final number = _asNumber(value)?.round();
  if (number == null || number < 0 || number >= choices.length) return null;
  return choices[number];
}
