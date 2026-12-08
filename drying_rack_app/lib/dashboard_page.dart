import 'dart:async';

import 'package:flutter/material.dart';

import 'blynk_api.dart';
import 'config.dart';
import 'rack_status.dart';
import 'tabs/camera_tab.dart';
import 'tabs/home_tab.dart';
import 'tabs/settings_tab.dart';
import 'tabs/weather_tab.dart';
import 'theme.dart';
import 'weather.dart';
import 'widgets/app_logo.dart';
import 'widgets/how_it_works.dart';
import 'widgets/section_card.dart';

// main page: home, camera, weather and settings tabs
class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key, required this.api, required this.weather});

  final BlynkApi api;
  final WeatherService weather;

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage>
    with WidgetsBindingObserver {
  static const _basicPins = ['v0', 'v1', 'v2', 'v3', 'v4', 'v5'];

  // fan, camera link, cold limit, check time, forecast, hang weight
  static const _extraPins = ['v6', 'v7', 'v8', 'v9', 'v10', 'v13'];

  // false if blynk rejects the extra pins (datastreams not created yet)
  bool _extrasAvailable = true;

  // 60 x 5 s = last 5 min
  static const _historyLength = 60;

  int _tab = 0;

  final List<double> _weights = [];
  RackStatus? _status;
  bool? _online;
  String? _error;
  DateTime? _updatedAt;
  bool _busy = false;
  bool _loading = false;

  WeatherReport? _weather;
  String? _weatherError;
  String? _forecastProblem;
  bool _weatherLoading = false;

  // demo only, not saved
  bool _testRain = false;

  Timer? _refreshTimer;
  Timer? _onlineTimer;
  Timer? _weatherTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _startPolling();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _stopPolling();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // stop polling in the background to save blynk messages
    if (state == AppLifecycleState.resumed) {
      _startPolling();
    } else if (state == AppLifecycleState.paused) {
      _stopPolling();
    }
  }

  void _startPolling() {
    _stopPolling();
    _refresh();
    _checkOnline();
    _loadWeather();
    _refreshTimer = Timer.periodic(refreshInterval, (_) => _refresh());
    _onlineTimer = Timer.periodic(onlineCheckInterval, (_) => _checkOnline());
    _weatherTimer =
        Timer.periodic(weatherRefreshInterval, (_) => _loadWeather());
  }

  void _stopPolling() {
    _refreshTimer?.cancel();
    _onlineTimer?.cancel();
    _weatherTimer?.cancel();
    _refreshTimer = null;
    _onlineTimer = null;
    _weatherTimer = null;
  }

  Future<void> _refresh() async {
    if (_loading) return;
    _loading = true;

    try {
      final values = await _readPins();
      if (!mounted) return;

      final next = RackStatus.fromBlynk(values);
      _announceChanges(_status, next);
      setState(() {
        _status = next;
        _error = null;
        _updatedAt = DateTime.now();
        _rememberWeight(next.weight);
      });
    } on BlynkException catch (e) {
      if (mounted) {
        setState(() => _error = e.message);
      }
    } finally {
      _loading = false;
    }
  }

  // pull down to refresh, also retry the extra pins in case they were just added
  Future<void> _pullToRefresh() async {
    _extrasAvailable = true;
    await Future.wait([_refresh(), _loadWeather()]);
  }

  // one missing datastream makes blynk reject the whole request,
  // so fall back to the basic pins
  Future<Map<String, dynamic>> _readPins() async {
    if (!_extrasAvailable) return widget.api.read(_basicPins);

    try {
      return await widget.api.read([..._basicPins, ..._extraPins]);
    } on BlynkException catch (e) {
      if (e.statusCode != 400) rethrow;
      _extrasAvailable = false;
      return widget.api.read(_basicPins);
    }
  }

  Future<void> _checkOnline() async {
    try {
      final online = await widget.api.isDeviceOnline();
      if (!mounted) return;
      final cameBack = online && _online != true;
      setState(() => _online = online);
      // board just restarted, send the forecast again
      if (cameBack) await _sendForecast();
    } on BlynkException {
      if (mounted) {
        setState(() => _online = null);
      }
    }
  }

  Future<void> _loadWeather() async {
    if (_weatherLoading) return;
    _weatherLoading = true;

    try {
      final report = await widget.weather.fetch();
      if (!mounted) return;
      setState(() {
        _weather = report;
        _weatherError = null;
      });
      await _sendForecast();
    } on WeatherException catch (e) {
      if (mounted) {
        setState(() => _weatherError = e.message);
      }
    } finally {
      _weatherLoading = false;
    }
  }

  Future<void> _refreshWeather() async {
    await _loadWeather();
    if (!mounted) return;
    _showMessage(_weatherError ?? 'Weather updated');
  }

  bool get _rainExpected =>
      _testRain || (_weather?.isRainExpected(rainChanceLimit) ?? false);

  // rain expected -> V11. sent after every weather check because the board
  // ignores it after 30 min
  Future<bool> _sendForecast({bool evenIfUnknown = false}) async {
    if (!_extrasAvailable) return false;
    if (_weather == null && !_testRain && !evenIfUnknown) return false;

    try {
      await widget.api.write('v11', _rainExpected ? 1 : 0);
      if (mounted && _forecastProblem != null) {
        setState(() => _forecastProblem = null);
      }
      return true;
    } on BlynkException catch (e) {
      if (mounted) {
        setState(() {
          _forecastProblem = e.statusCode == 400
              ? 'Add the V11 datastream in Blynk so the rack gets the forecast.'
              : "Couldn't send the forecast to the rack. ${e.message}";
        });
      }
      return false;
    }
  }

  void _rememberWeight(double? weight) {
    if (weight == null) return;
    _weights.add(weight);
    if (_weights.length > _historyLength) {
      _weights.removeAt(0);
    }
  }

  void _announceChanges(RackStatus? before, RackStatus after) {
    if (before == null) return;

    if (after.isRaining && !before.isRaining) {
      _showMessage("It's raining! The rack is coming in.");
    } else if (after.phase == RackPhase.forecast &&
        before.phase != RackPhase.forecast) {
      _showMessage('Rain is coming, so the rack stays inside.');
    } else if (after.phase == RackPhase.cold &&
        before.phase != RackPhase.cold) {
      _showMessage("It's getting cold. The rack is coming in.");
    } else if (after.phase == RackPhase.dry && before.phase != RackPhase.dry) {
      _showMessage('Your clothes are dry!');
    } else if (after.phase == RackPhase.drying &&
        before.phase != RackPhase.drying &&
        before.phase != RackPhase.weighing) {
      _showMessage('The rack went out to dry your clothes.');
    }
  }

  void _showMessage(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  void _showHelp() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => const HelpSheet(),
    );
  }

  Future<void> _setAutoMode(bool on) {
    return _send(
      pin: 'v5',
      value: on ? 1 : 0,
      preview: (status) => status.copyWith(autoMode: on),
      done: on ? 'Automatic mode is on' : 'Manual mode is on',
    );
  }

  Future<void> _moveRack({required bool bringIn}) {
    return _send(
      pin: 'v3',
      value: bringIn ? 1 : 0,
      preview: (status) => status.copyWith(rackIn: bringIn, autoMode: false),
      done: bringIn ? 'Bringing the rack in' : 'Sending the rack out',
    );
  }

  Future<void> _setFanMode(FanMode mode) {
    final done = mode == FanMode.auto
        ? 'Fan is on automatic'
        : (mode == FanMode.on ? 'Fan turned on' : 'Fan turned off');
    return _send(
      pin: 'v6',
      value: mode.index,
      preview: (status) => status.copyWith(fanMode: mode),
      done: done,
    );
  }

  Future<void> _setColdLimit(double limit) {
    return _send(
      pin: 'v8',
      value: limit.round(),
      preview: (status) => status.copyWith(coldLimit: limit),
      done: limit <= 0
          ? 'Cold weather setting is off'
          : 'The rack comes in below ${limit.round()} °C',
    );
  }

  Future<void> _setCheckInterval(int seconds) {
    return _send(
      pin: 'v9',
      value: seconds,
      preview: (status) => status.copyWith(checkSeconds: seconds),
      done: 'Checking the weight every ${checkIntervalText(seconds)}',
    );
  }

  Future<void> _setHangWeight(double grams) {
    return _send(
      pin: 'v13',
      value: grams.round(),
      preview: (status) => status.copyWith(hangWeight: grams),
      done: 'Counts as clothes from ${grams.round()} g',
    );
  }

  // ask first, zeroing with clothes on would count them as 0 g
  Future<void> _zeroScale() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Zero the scale?'),
        content: const Text(
          'Take everything off the rack first. Anything on it now will become '
              '0 g.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Zero it'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    await _send(
      pin: 'v12',
      value: 1,
      preview: (status) => status,
      done: 'Zeroing the scale…',
    );
  }

  Future<void> _setForecastAction(ForecastAction action) {
    return _send(
      pin: 'v10',
      value: action.index,
      preview: (status) => status.copyWith(forecastAction: action),
      done: _forecastActionDone(action),
    );
  }

  Future<void> _setTestRain(bool on) async {
    setState(() => _testRain = on);
    final sent = await _sendForecast(evenIfUnknown: true);
    if (!mounted) return;
    if (!sent) return; // error is shown on the weather tab

    final action = _status?.forecastAction ?? ForecastAction.ignore;
    if (!on) {
      _showMessage('Back to the real forecast');
    } else if (action == ForecastAction.ignore) {
      _showMessage(
        'Pretending rain is coming. Pick "Keep wet clothes inside" or "Bring '
            'the rack in" to see the rack move.',
      );
    } else {
      _showMessage('Pretending rain is coming');
    }

    // wait for the board, then refresh
    await Future<void>.delayed(const Duration(seconds: 3));
    if (mounted) await _refresh();
  }

  Future<void> _send({
    required String pin,
    required int value,
    required RackStatus Function(RackStatus status) preview,
    required String done,
  }) async {
    // update the screen first, then check what the board did
    final current = _status;
    setState(() {
      _busy = true;
      if (current != null) {
        _status = preview(current);
      }
    });

    try {
      await widget.api.write(pin, value);
      if (mounted) _showMessage(done);
    } on BlynkException catch (e) {
      if (mounted) _showMessage(e.message);
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }

    // servo takes about 3 s
    await Future<void>.delayed(const Duration(seconds: 3));
    if (mounted) await _refresh();
  }

  Widget? _notice() {
    final error = _error;
    if (error != null) {
      return NoticeBox(
        icon: Icons.cloud_off,
        text: error,
        color: AppColors.alert,
        background: AppColors.alertSoft,
      );
    }
    if (_online == false) {
      return const NoticeBox(
        icon: Icons.wifi_off,
        text: 'The rack is offline. Showing its last readings.',
        color: AppColors.inkSoft,
        background: AppColors.card,
      );
    }
    return null;
  }

  Widget _currentTab() {
    final status = _status;

    switch (_tab) {
      case 1:
        return CameraTab(url: status?.cameraUrl ?? defaultCameraUrl);
      case 2:
        return WeatherTab(
          report: _weather,
          error: _weatherError,
          problem: _forecastProblem,
          action: status?.forecastAction,
          testRain: _testRain,
          available: _extrasAvailable && status != null,
          busy: _busy,
          onRefresh: _refreshWeather,
          onActionChanged: _setForecastAction,
          onTestRainChanged: _setTestRain,
        );
      case 3:
        return SettingsTab(
          status: status,
          available: _extrasAvailable,
          busy: _busy,
          online: _online,
          updatedAt: _updatedAt,
          onFanModeChanged: _setFanMode,
          onColdLimitChanged: _setColdLimit,
          onCheckIntervalChanged: _setCheckInterval,
          onHangWeightChanged: _setHangWeight,
          onZeroScale: _zeroScale,
        );
      default:
        return HomeTab(
          status: status,
          weights: List<double>.of(_weights),
          weather: _weather,
          testRain: _testRain,
          busy: _busy,
          updatedAt: _updatedAt,
          onAutoModeChanged: _setAutoMode,
          onBringIn: () => _moveRack(bringIn: true),
          onSendOut: () => _moveRack(bringIn: false),
          onOpenWeather: () => setState(() => _tab = 2),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final notice = _notice();

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: const _BrandTitle(),
        actions: [
          _OnlineChip(online: _online),
          IconButton(
            tooltip: 'How it works',
            onPressed: _showHelp,
            icon: const Icon(Icons.help_outline),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        children: [
          if (notice != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: notice,
            ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _pullToRefresh,
              child: _currentTab(),
            ),
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (index) => setState(() => _tab = index),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.videocam_outlined),
            selectedIcon: Icon(Icons.videocam),
            label: 'Camera',
          ),
          NavigationDestination(
            icon: Icon(Icons.cloud_outlined),
            selectedIcon: Icon(Icons.cloud),
            label: 'Weather',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings),
            label: 'Settings',
          ),
        ],
      ),
    );
  }
}

String _forecastActionDone(ForecastAction action) {
  switch (action) {
    case ForecastAction.ignore:
      return 'The forecast is only shown';
    case ForecastAction.keepIn:
      return 'Wet clothes stay inside when rain is coming';
    case ForecastAction.bringIn:
      return 'The rack comes in when rain is coming';
  }
}

// logo + app name
class _BrandTitle extends StatelessWidget {
  const _BrandTitle();

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const AppLogo(size: 40),
        const SizedBox(width: 10),
        Flexible(
          child: Text(
            'Drying Rack',
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  color: AppColors.ink,
                  fontWeight: FontWeight.w700,
                ),
          ),
        ),
      ],
    );
  }
}

class _OnlineChip extends StatelessWidget {
  const _OnlineChip({required this.online});

  final bool? online;

  @override
  Widget build(BuildContext context) {
    final value = online;
    final String label;
    final Color dot;
    final Color background;
    if (value == null) {
      label = 'Checking';
      dot = AppColors.inkSoft;
      background = AppColors.card;
    } else if (value) {
      label = 'Online';
      dot = AppColors.fresh;
      background = AppColors.freshSoft;
    } else {
      label = 'Offline';
      dot = AppColors.alert;
      background = AppColors.alertSoft;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: AppColors.ink,
                  fontWeight: FontWeight.w600,
                ),
          ),
        ],
      ),
    );
  }
}
