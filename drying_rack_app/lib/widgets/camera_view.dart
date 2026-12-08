import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

// ESP32-CAM stream. MJPEG = jpeg after jpeg in one response,
// each jpeg starts with FF D8 and ends with FF D9
class CameraView extends StatefulWidget {
  const CameraView({super.key, required this.url});

  final String url;

  @override
  State<CameraView> createState() => _CameraViewState();
}

class _CameraViewState extends State<CameraView> with WidgetsBindingObserver {
  static const _connectTimeout = Duration(seconds: 8);
  static const _retryDelay = Duration(seconds: 4);
  static const _maxFrameBytes = 400 * 1024;

  final List<int> _buffer = [];
  http.Client? _client;
  StreamSubscription<List<int>>? _subscription;
  Timer? _retryTimer;

  Uint8List? _frame;
  String? _problem;
  bool _paused = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _connect();
  }

  @override
  void didUpdateWidget(CameraView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url) {
      _frame = null;
      _problem = null;
      _connect();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // camera only allows 1 viewer, disconnect in the background
    if (state == AppLifecycleState.paused) {
      _stop();
    } else if (state == AppLifecycleState.resumed) {
      _connect();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _stop();
    super.dispose();
  }

  Future<void> _connect() async {
    _stop();
    if (_paused) return;

    final client = http.Client();
    _client = client;

    try {
      final request = http.Request('GET', Uri.parse(widget.url));
      final response = await client.send(request).timeout(_connectTimeout);

      // page closed or a newer connection started
      if (!mounted || client != _client) return;

      if (response.statusCode != 200) {
        _fail('Camera error ${response.statusCode}.');
        return;
      }

      _subscription = response.stream.listen(
        _onData,
        onError: (Object error) => _fail('The camera stopped.'),
        onDone: () => _fail('The camera stopped.'),
        cancelOnError: true,
      );
    } catch (_) {
      if (mounted && client == _client) {
        _fail("Can't see the camera. Connect this phone to the same Wi-Fi or "
            "hotspot as the rack.");
      }
    }
  }

  void _onData(List<int> chunk) {
    _buffer.addAll(chunk);

    while (true) {
      final start = _findMarker(0xD8, 0);
      if (start == -1) {
        // keep the last byte in case FF D8 is split between chunks
        if (_buffer.length > 1) {
          _buffer.removeRange(0, _buffer.length - 1);
        }
        return;
      }

      final end = _findMarker(0xD9, start + 2);
      if (end == -1) {
        // frame not complete yet
        if (start > 0) {
          _buffer.removeRange(0, start);
        }
        if (_buffer.length > _maxFrameBytes) {
          _buffer.clear();
        }
        return;
      }

      final frame = Uint8List.fromList(_buffer.sublist(start, end + 2));
      _buffer.removeRange(0, end + 2);
      if (mounted) {
        setState(() {
          _frame = frame;
          _problem = null;
        });
      }
    }
  }

  // index of FF <marker>, -1 if not found
  int _findMarker(int marker, int from) {
    for (var i = from; i < _buffer.length - 1; i++) {
      if (_buffer[i] == 0xFF && _buffer[i + 1] == marker) return i;
    }
    return -1;
  }

  void _fail(String problem) {
    _stop();
    if (!mounted) return;
    setState(() {
      _problem = problem;
      _frame = null;
    });
    _retryTimer = Timer(_retryDelay, _connect);
  }

  void _stop() {
    _retryTimer?.cancel();
    _retryTimer = null;
    _subscription?.cancel();
    _subscription = null;
    _client?.close();
    _client = null;
    _buffer.clear();
  }

  void _togglePause() {
    setState(() => _paused = !_paused);
    if (_paused) {
      _stop();
    } else {
      _connect();
    }
  }

  @override
  Widget build(BuildContext context) {
    final frame = _frame;
    final live = frame != null && _problem == null && !_paused;

    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: AspectRatio(
        aspectRatio: 4 / 3,
        child: Stack(
          fit: StackFit.expand,
          children: [
            const ColoredBox(color: Color(0xFF17212B)),
            if (frame != null)
              Image.memory(
                frame,
                fit: BoxFit.cover,
                gaplessPlayback: true,
                errorBuilder: (context, error, stackTrace) =>
                    const SizedBox.shrink(),
              )
            else
              _CameraMessage(
                problem: _problem,
                paused: _paused,
                onRetry: _connect,
              ),
            Positioned(
              left: 12,
              top: 12,
              child: _Tag(
                text: live ? 'Live' : (_paused ? 'Paused' : 'Camera'),
                live: live,
              ),
            ),
            Positioned(
              right: 8,
              bottom: 8,
              child: Material(
                color: const Color(0x99000000),
                shape: const CircleBorder(),
                child: IconButton(
                  onPressed: _togglePause,
                  color: Colors.white,
                  tooltip: _paused ? 'Play camera' : 'Pause camera',
                  icon: Icon(
                    _paused ? Icons.play_arrow_rounded : Icons.pause_rounded,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CameraMessage extends StatelessWidget {
  const _CameraMessage({
    required this.problem,
    required this.paused,
    required this.onRetry,
  });

  final String? problem;
  final bool paused;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final text = problem;

    if (paused) {
      return const Center(
        child: Text('Camera paused', style: TextStyle(color: Colors.white70)),
      );
    }

    if (text == null) {
      return const Center(
        child: CircularProgressIndicator(color: Colors.white70),
      );
    }

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.videocam_off, color: Colors.white70, size: 32),
            const SizedBox(height: 8),
            Text(
              text,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white),
            ),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: onRetry,
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.white,
                side: const BorderSide(color: Colors.white54),
              ),
              child: const Text('Try again'),
            ),
          ],
        ),
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({required this.text, required this.live});

  final String text;
  final bool live;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: const Color(0x99000000),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (live) ...[
            Container(
              width: 7,
              height: 7,
              decoration: const BoxDecoration(
                color: Color(0xFFFF5A4E),
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 6),
          ],
          Text(
            text,
            style: const TextStyle(color: Colors.white, fontSize: 12),
          ),
        ],
      ),
    );
  }
}
