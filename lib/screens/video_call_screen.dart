import 'dart:async';
import 'package:flutter/material.dart';
import 'package:livekit_client/livekit_client.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import '../services/livekit_token_service.dart';

// Self-contained colours so this screen never depends on theme constants.
const Color _kGreen = Color(0xFF2E7D32);
const Color _kLeaf = Color(0xFF66BB6A);
const Color _kNight = Color(0xFF0F1D14);
const Color _kForest = Color(0xFF173A22);
const Color _kRed = Color(0xFFD32F2F);

Color _a(Color c, double opacity) => c.withAlpha((opacity * 255).round());

enum _Phase { intro, connecting, live, ended, error }

class VideoCallScreen extends StatefulWidget {
  /// Location, weather etc. sent to the AI expert so it can give local advice.
  final Map<String, dynamic> farmContext;

  const VideoCallScreen({
    Key? key,
    this.farmContext = const <String, dynamic>{},
  }) : super(key: key);

  @override
  State<VideoCallScreen> createState() => _VideoCallScreenState();
}

class _VideoCallScreenState extends State<VideoCallScreen> {
  _Phase _phase = _Phase.intro;
  String _status = '';
  String? _message;
  bool _needsSettings = false;

  Room? _room;
  EventsListener<RoomEvent>? _events;

  RemoteVideoTrack? _remoteVideo;
  LocalVideoTrack? _localVideo;
  RemoteParticipant? _agent;
  bool _agentSpeaking = false;

  bool _micOn = true;
  bool _camOn = true;
  bool _backCamera = true;
  bool _ending = false;

  int _seconds = 0;
  Timer? _timer;
  int _attempt = 0; // lets us ignore results from a cancelled attempt

  @override
  void dispose() {
    _attempt++;
    _timer?.cancel();
    unawaited(_teardown());
    super.dispose();
  }

  bool _alive(int attempt) => mounted && attempt == _attempt;

  // ───────────────────────── call lifecycle ─────────────────────────

  Future<void> _start() async {
    final attempt = ++_attempt;
    _ending = false;
    setState(() {
      _phase = _Phase.connecting;
      _status = 'Checking permissions…';
      _message = null;
      _needsSettings = false;
    });

    final cam = await Permission.camera.request();
    final mic = await Permission.microphone.request();
    if (!_alive(attempt)) return;

    if (!mic.isGranted) {
      _fail(
        'Microphone access is needed to talk to the expert.',
        settings: mic.isPermanentlyDenied,
      );
      return;
    }
    _camOn = cam.isGranted;

    Room? room;
    try {
      setState(() => _status = 'Contacting server…');
      final creds = await LiveKitTokenService.fetch(
        identity: 'farmer_${DateTime.now().millisecondsSinceEpoch}',
        name: 'Farmer',
        farmContext: widget.farmContext,
      );
      if (!_alive(attempt)) return;

      setState(() => _status = 'Joining the call…');
      room = Room(
        roomOptions: RoomOptions(
          adaptiveStream: true,
          dynacast: true,
          defaultCameraCaptureOptions:
              CameraCaptureOptions(cameraPosition: CameraPosition.back),
        ),
      );
      _room = room;
      _backCamera = true;
      _events = room.createListener()
        ..on<RoomDisconnectedEvent>((_) => _onDisconnected())
        ..listen((_) => _sync());

      await room.connect(creds.url, creds.token);
      if (!_alive(attempt)) {
        unawaited(room.disconnect());
        return;
      }

      try {
        await room.localParticipant?.setMicrophoneEnabled(true);
      } catch (_) {
        _micOn = false;
      }
      if (_camOn) {
        try {
          await room.localParticipant?.setCameraEnabled(true);
        } catch (_) {
          _camOn = false;
        }
      }
      try {
        await Hardware.instance.setSpeakerphoneOn(true);
      } catch (_) {}
      try {
        await WakelockPlus.enable();
      } catch (_) {}
      if (!_alive(attempt)) return;

      _seconds = 0;
      _timer?.cancel();
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() => _seconds++);
      });
      setState(() => _phase = _Phase.live);
      _sync();
    } catch (e) {
      if (!_alive(attempt)) return;
      await _teardown();
      _fail(_friendly(e));
    }
  }

  String _friendly(Object e) {
    if (e is TimeoutException) {
      return 'The server took too long to respond. Check your internet and try again.';
    }
    final text = e.toString().replaceFirst('Exception: ', '');
    return text.isEmpty ? 'Could not start the call.' : text;
  }

  void _fail(String message, {bool settings = false}) {
    if (!mounted) return;
    setState(() {
      _phase = _Phase.error;
      _message = message;
      _needsSettings = settings;
    });
  }

  void _sync() {
    final room = _room;
    if (room == null || !mounted) return;

    RemoteParticipant? agent;
    for (final p in room.remoteParticipants.values) {
      if (p.kind == ParticipantKind.AGENT) {
        agent = p;
        break;
      }
      agent ??= p;
    }

    RemoteVideoTrack? remote;
    if (agent != null) {
      for (final pub in agent.trackPublications.values) {
        final t = pub.track;
        if (t is RemoteVideoTrack && !pub.muted) {
          remote = t;
          break;
        }
      }
    }

    LocalVideoTrack? local;
    final lp = room.localParticipant;
    if (lp != null) {
      for (final pub in lp.trackPublications.values) {
        final t = pub.track;
        if (t is LocalVideoTrack) {
          local = t;
          break;
        }
      }
    }

    setState(() {
      _agent = agent;
      _agentSpeaking = agent?.isSpeaking ?? false;
      _remoteVideo = remote;
      _localVideo = local;
    });
  }

  void _onDisconnected() {
    if (_ending || !mounted || _phase != _Phase.live) return;
    _timer?.cancel();
    setState(() {
      _phase = _Phase.ended;
      _message = 'The connection was lost.';
      _remoteVideo = null;
      _localVideo = null;
      _agent = null;
    });
    unawaited(_teardown());
  }

  Future<void> _end() async {
    _ending = true;
    _timer?.cancel();
    setState(() {
      _phase = _Phase.ended;
      _message = null;
      _remoteVideo = null;
      _localVideo = null;
      _agent = null;
    });
    await _teardown();
  }

  void _cancelConnecting() {
    _attempt++;
    unawaited(_teardown());
    setState(() => _phase = _Phase.intro);
  }

  Future<void> _teardown() async {
    _timer?.cancel();
    _timer = null;
    final events = _events;
    final room = _room;
    _events = null;
    _room = null;
    try {
      await events?.dispose();
    } catch (_) {}
    try {
      await room?.disconnect();
    } catch (_) {}
    try {
      await room?.dispose();
    } catch (_) {}
    try {
      await WakelockPlus.disable();
    } catch (_) {}
  }

  // ───────────────────────── controls ─────────────────────────

  Future<void> _toggleMic() async {
    final next = !_micOn;
    setState(() => _micOn = next);
    try {
      await _room?.localParticipant?.setMicrophoneEnabled(next);
    } catch (_) {
      if (mounted) setState(() => _micOn = !next);
    }
  }

  Future<void> _toggleCamera() async {
    final next = !_camOn;
    if (next && !(await Permission.camera.status).isGranted) {
      final r = await Permission.camera.request();
      if (!r.isGranted) {
        _snack('Camera permission is turned off.');
        return;
      }
    }
    setState(() => _camOn = next);
    try {
      await _room?.localParticipant?.setCameraEnabled(next);
    } catch (_) {
      if (mounted) setState(() => _camOn = !next);
    }
    _sync();
  }

  Future<void> _flipCamera() async {
    final track = _localVideo;
    if (track == null || !_camOn) return;
    final next = _backCamera ? CameraPosition.front : CameraPosition.back;
    try {
      await track.setCameraPosition(next);
      if (mounted) setState(() => _backCamera = !_backCamera);
    } catch (_) {
      _snack('Could not switch the camera.');
    }
  }

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _confirmEnd() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('End the call?'),
        content: const Text('Your conversation with the expert will stop.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Keep talking'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: _kRed),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('End call'),
          ),
        ],
      ),
    );
    if (yes == true && mounted) _end();
  }

  String _clock(int s) =>
      '${(s ~/ 60).toString().padLeft(2, '0')}:${(s % 60).toString().padLeft(2, '0')}';

  // ───────────────────────── build ─────────────────────────

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _phase != _Phase.live,
      onPopInvoked: (didPop) {
        if (!didPop) _confirmEnd();
      },
      child: Scaffold(
        backgroundColor: _kNight,
        body: AnimatedSwitcher(
          duration: const Duration(milliseconds: 250),
          child: KeyedSubtree(
            key: ValueKey(_phase),
            child: _content(),
          ),
        ),
      ),
    );
  }

  Widget _content() {
    switch (_phase) {
      case _Phase.intro:
        return _intro();
      case _Phase.connecting:
        return _connecting();
      case _Phase.live:
        return _live();
      case _Phase.ended:
      case _Phase.error:
        return _result();
    }
  }

  // ───────────────────────── intro ─────────────────────────

  Widget _intro() {
    final loc = widget.farmContext['location']?.toString();
    return _Backdrop(
      child: SafeArea(
        child: Column(
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: IconButton(
                icon: const Icon(Icons.close_rounded, color: Colors.white),
                onPressed: () => Navigator.maybePop(context),
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 28),
                child: Column(
                  children: [
                    const SizedBox(height: 8),
                    const _AgentAvatar(size: 116, speaking: false),
                    const SizedBox(height: 22),
                    const Text(
                      'Talk to your farm expert',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'A live AI agronomist that can see your crop and answer your questions.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: _a(Colors.white, 0.72),
                        fontSize: 15,
                        height: 1.45,
                      ),
                    ),
                    if (loc != null && loc.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      _Pill(
                        icon: Icons.location_on_rounded,
                        text: 'Advice for $loc',
                      ),
                    ],
                    const SizedBox(height: 28),
                    const _Feature(
                      icon: Icons.videocam_rounded,
                      text: 'Show a leaf, pest or field through your camera',
                    ),
                    const _Feature(
                      icon: Icons.mic_rounded,
                      text: 'Just speak – no typing needed',
                    ),
                    const _Feature(
                      icon: Icons.bolt_rounded,
                      text: 'Get quick, practical advice right away',
                    ),
                    const SizedBox(height: 12),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
              child: SizedBox(
                width: double.infinity,
                height: 58,
                child: FilledButton.icon(
                  onPressed: _start,
                  icon: const Icon(Icons.videocam_rounded, size: 26),
                  label: const Text(
                    'Start call',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                  ),
                  style: FilledButton.styleFrom(
                    backgroundColor: _kLeaf,
                    foregroundColor: _kNight,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ───────────────────────── connecting ─────────────────────────

  Widget _connecting() {
    return _Backdrop(
      child: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const _AgentAvatar(size: 104, speaking: true),
                    const SizedBox(height: 28),
                    const SizedBox(
                      width: 26,
                      height: 26,
                      child: CircularProgressIndicator(
                        strokeWidth: 3,
                        color: _kLeaf,
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      _status,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'This only takes a moment',
                      style: TextStyle(color: _a(Colors.white, 0.6)),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
              child: SizedBox(
                width: double.infinity,
                height: 54,
                child: OutlinedButton(
                  onPressed: _cancelConnecting,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: BorderSide(color: _a(Colors.white, 0.4)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                    ),
                  ),
                  child: const Text(
                    'Cancel',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ───────────────────────── live ─────────────────────────

  Widget _live() {
    final remote = _remoteVideo;
    final local = _localVideo;
    final top = MediaQuery.of(context).padding.top;

    Widget bg;
    if (remote != null) {
      bg = VideoTrackRenderer(
        remote,
        key: ValueKey(remote.sid),
        fit: VideoViewFit.cover,
      );
    } else if (local != null && _camOn) {
      bg = VideoTrackRenderer(
        local,
        key: ValueKey(local.sid),
        fit: VideoViewFit.cover,
      );
    } else {
      bg = _Backdrop(
        child: Center(
          child: _AgentAvatar(size: 150, speaking: _agentSpeaking),
        ),
      );
    }

    final agentStatus = _agent == null
        ? 'Joining…'
        : _agentSpeaking
            ? 'Speaking…'
            : 'Listening';

    return Stack(
      fit: StackFit.expand,
      children: [
        bg,

        // top scrim + info
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: Container(
            padding: EdgeInsets.fromLTRB(16, top + 10, 16, 24),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [_a(Colors.black, 0.6), _a(Colors.black, 0)],
              ),
            ),
            child: Row(
              children: [
                _AgentAvatar(size: 44, speaking: _agentSpeaking),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Farm expert',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        agentStatus,
                        style: TextStyle(
                          color: _agentSpeaking
                              ? _kLeaf
                              : _a(Colors.white, 0.75),
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  decoration: BoxDecoration(
                    color: _a(Colors.black, 0.45),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: const BoxDecoration(
                          color: _kRed,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 7),
                      Text(
                        _clock(_seconds),
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 13.5,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),

        // picture-in-picture of your camera (only when the expert shows video)
        if (remote != null && local != null && _camOn)
          Positioned(
            top: top + 84,
            right: 16,
            child: Container(
              width: 104,
              height: 144,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: _a(Colors.white, 0.7), width: 2),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: VideoTrackRenderer(
                  local,
                  key: ValueKey(local.sid),
                  fit: VideoViewFit.cover,
                ),
              ),
            ),
          ),

        // joining banner
        if (_agent == null)
          Positioned(
            left: 0,
            right: 0,
            bottom: 150,
            child: Center(
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: BoxDecoration(
                  color: _a(Colors.black, 0.6),
                  borderRadius: BorderRadius.circular(24),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.4,
                        color: _kLeaf,
                      ),
                    ),
                    SizedBox(width: 10),
                    Text(
                      'Expert is joining…',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

        // bottom scrim + controls
        Positioned(
          bottom: 0,
          left: 0,
          right: 0,
          child: Container(
            padding: const EdgeInsets.fromLTRB(16, 40, 16, 0),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.bottomCenter,
                end: Alignment.topCenter,
                colors: [_a(Colors.black, 0.75), _a(Colors.black, 0)],
              ),
            ),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    _RoundButton(
                      icon: _micOn
                          ? Icons.mic_rounded
                          : Icons.mic_off_rounded,
                      label: _micOn ? 'Mute' : 'Unmute',
                      active: !_micOn,
                      onTap: _toggleMic,
                    ),
                    _RoundButton(
                      icon: _camOn
                          ? Icons.videocam_rounded
                          : Icons.videocam_off_rounded,
                      label: _camOn ? 'Camera' : 'Camera off',
                      active: !_camOn,
                      onTap: _toggleCamera,
                    ),
                    _RoundButton(
                      icon: Icons.flip_camera_android_rounded,
                      label: 'Flip',
                      onTap: _camOn ? _flipCamera : null,
                    ),
                    _RoundButton(
                      icon: Icons.call_end_rounded,
                      label: 'End',
                      danger: true,
                      onTap: _confirmEnd,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ───────────────────────── ended / error ─────────────────────────

  Widget _result() {
    final isError = _phase == _Phase.error;
    final talked = _seconds > 0 && !isError;

    return _Backdrop(
      child: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 32),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 92,
                        height: 92,
                        decoration: BoxDecoration(
                          color: _a(isError ? _kRed : _kLeaf, 0.16),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          isError
                              ? Icons.error_outline_rounded
                              : Icons.check_circle_outline_rounded,
                          size: 48,
                          color: isError ? const Color(0xFFFF8A80) : _kLeaf,
                        ),
                      ),
                      const SizedBox(height: 20),
                      Text(
                        isError ? 'Couldn\'t start the call' : 'Call ended',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 10),
                      if (_message != null)
                        Text(
                          _message!,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: _a(Colors.white, 0.75),
                            fontSize: 15,
                            height: 1.45,
                          ),
                        ),
                      if (talked) ...[
                        const SizedBox(height: 6),
                        Text(
                          'Duration ${_clock(_seconds)}',
                          style: TextStyle(
                            color: _a(Colors.white, 0.75),
                            fontSize: 15,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
              child: Column(
                children: [
                  if (isError && _needsSettings) ...[
                    SizedBox(
                      width: double.infinity,
                      height: 54,
                      child: OutlinedButton.icon(
                        onPressed: openAppSettings,
                        icon: const Icon(Icons.settings_rounded),
                        label: const Text('Open settings'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          side: BorderSide(color: _a(Colors.white, 0.4)),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                  SizedBox(
                    width: double.infinity,
                    height: 56,
                    child: FilledButton.icon(
                      onPressed: _start,
                      icon: Icon(isError
                          ? Icons.refresh_rounded
                          : Icons.videocam_rounded),
                      label: Text(
                        isError ? 'Try again' : 'Call again',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor: _kLeaf,
                        foregroundColor: _kNight,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  TextButton(
                    onPressed: () => Navigator.maybePop(context),
                    child: Text(
                      'Close',
                      style: TextStyle(
                        color: _a(Colors.white, 0.8),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ───────────────────────── small widgets ─────────────────────────

class _Backdrop extends StatelessWidget {
  final Widget child;
  const _Backdrop({required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      height: double.infinity,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [_kNight, _kForest],
        ),
      ),
      child: child,
    );
  }
}

class _AgentAvatar extends StatelessWidget {
  final double size;
  final bool speaking;
  const _AgentAvatar({required this.size, required this.speaking});

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [_kLeaf, _kGreen],
        ),
        border: Border.all(color: _a(Colors.white, 0.85), width: size > 80 ? 3 : 2),
        boxShadow: speaking
            ? [
                BoxShadow(
                  color: _a(_kLeaf, 0.6),
                  blurRadius: size * 0.4,
                  spreadRadius: size * 0.08,
                ),
              ]
            : const [],
      ),
      child: Icon(Icons.eco_rounded, color: Colors.white, size: size * 0.5),
    );
  }
}

class _Feature extends StatelessWidget {
  final IconData icon;
  final String text;
  const _Feature({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: _a(Colors.white, 0.07),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: _a(Colors.white, 0.10)),
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: _a(_kLeaf, 0.2),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: _kLeaf, size: 22),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                text,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                  height: 1.3,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  final IconData icon;
  final String text;
  const _Pill({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: _a(_kLeaf, 0.18),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _a(_kLeaf, 0.45)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: _kLeaf),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RoundButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool active;
  final bool danger;

  const _RoundButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.active = false,
    this.danger = false,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    final Color bg = danger
        ? _kRed
        : active
            ? Colors.white
            : _a(Colors.white, enabled ? 0.20 : 0.08);
    final Color fg = active && !danger
        ? _kNight
        : _a(Colors.white, enabled ? 1 : 0.4);
    final double size = danger ? 66 : 58;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Material(
          color: bg,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox(
              width: size,
              height: size,
              child: Icon(icon, color: fg, size: danger ? 30 : 26),
            ),
          ),
        ),
        const SizedBox(height: 7),
        Text(
          label,
          style: TextStyle(
            color: _a(Colors.white, enabled ? 0.85 : 0.4),
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}
