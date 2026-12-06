import 'dart:async';

import 'package:flutter/material.dart';
import 'package:livekit_client/livekit_client.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../services/livekit_token_service.dart';

const Color _kGreen = Color(0xFF2E7D32);
const Color _kLeaf = Color(0xFF66BB6A);
const Color _kNight = Color(0xFF0F1D14);

enum _Phase { intro, connecting, live, ended, error }

class VideoCallScreen extends StatefulWidget {
  const VideoCallScreen({
    super.key,
    this.farmContext = const <String, dynamic>{},
  });

  /// Optional info sent to the expert, e.g. {'location': 'Pune', 'crop': 'Wheat'}
  final Map<String, dynamic> farmContext;

  @override
  State<VideoCallScreen> createState() => _VideoCallScreenState();
}

class _VideoCallScreenState extends State<VideoCallScreen> {
  _Phase _phase = _Phase.intro;
  String _error = '';

  Room? _room;
  EventsListener<RoomEvent>? _events;
  Timer? _timer;
  int _seconds = 0;

  bool _micOn = true;
  bool _camOn = true;
  bool _frontCamera = false;

  // ───────────────────────── lifecycle ─────────────────────────

  @override
  void dispose() {
    _timer?.cancel();
    _teardown();
    super.dispose();
  }

  Future<void> _start() async {
    setState(() {
      _phase = _Phase.connecting;
      _error = '';
      _seconds = 0;
      _frontCamera = false;
    });

    try {
      final mic = await Permission.microphone.request();
      if (!mic.isGranted) {
        throw const CallException(
            'Microphone permission is needed to talk to the expert. Please allow it in Settings.');
      }
      final cam = await Permission.camera.request();
      _camOn = cam.isGranted;
      _micOn = true;

      final creds = await LiveKitTokenService.fetch(
        identity: 'farmer-${DateTime.now().millisecondsSinceEpoch}',
        name: 'Farmer',
        farmContext: widget.farmContext,
      );

      final room = Room(
        roomOptions: RoomOptions(
          adaptiveStream: true,
          dynacast: true,
          defaultCameraCaptureOptions:
              CameraCaptureOptions(cameraPosition: CameraPosition.back),
        ),
      );
      _room = room;
      _events = room.createListener()..listen(_onEvent);

      await room.connect(creds.url, creds.token);
      await room.localParticipant?.setMicrophoneEnabled(true);
      if (_camOn) {
        await room.localParticipant?.setCameraEnabled(true);
      }
      try {
        await Hardware.instance.setSpeakerphoneOn(true);
      } catch (_) {}
      await WakelockPlus.enable();

      if (!mounted) return;
      _timer?.cancel();
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted && _phase == _Phase.live) {
          setState(() => _seconds++);
        }
      });
      setState(() => _phase = _Phase.live);
    } catch (e) {
      await _teardown();
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _phase = _Phase.error;
      });
    }
  }

  Future<void> _teardown() async {
    _timer?.cancel();
    try {
      await WakelockPlus.disable();
    } catch (_) {}
    final room = _room;
    final events = _events;
    _room = null;
    _events = null;
    try {
      await events?.dispose();
    } catch (_) {}
    if (room != null) {
      try {
        await room.disconnect();
      } catch (_) {}
      try {
        await room.dispose();
      } catch (_) {}
    }
  }

  void _onEvent(RoomEvent event) {
    if (!mounted) return;
    if (event is RoomDisconnectedEvent && _phase == _Phase.live) {
      _timer?.cancel();
      setState(() => _phase = _Phase.ended);
      _teardown();
    } else {
      setState(() {});
    }
  }

  Future<void> _endCall() async {
    await _teardown();
    if (!mounted) return;
    setState(() => _phase = _Phase.ended);
  }

  Future<void> _confirmEnd() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('End call?'),
        content: const Text('You will leave the conversation with the expert.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Stay'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('End call'),
          ),
        ],
      ),
    );
    if (ok == true) await _endCall();
  }

  // ───────────────────────── controls ─────────────────────────

  Future<void> _toggleMic() async {
    final next = !_micOn;
    try {
      await _room?.localParticipant?.setMicrophoneEnabled(next);
      if (mounted) setState(() => _micOn = next);
    } catch (_) {
      _snack('Could not change microphone.');
    }
  }

  Future<void> _toggleCam() async {
    final next = !_camOn;
    try {
      if (next) {
        final cam = await Permission.camera.request();
        if (!cam.isGranted) {
          _snack('Camera permission is not allowed.');
          return;
        }
      }
      await _room?.localParticipant?.setCameraEnabled(next);
      if (mounted) setState(() => _camOn = next);
    } catch (_) {
      _snack('Could not change camera.');
    }
  }

  Future<void> _flipCamera() async {
    final track = _localCameraTrack;
    if (track == null) return;
    final next = !_frontCamera;
    try {
      await track.setCameraPosition(
          next ? CameraPosition.front : CameraPosition.back);
      if (mounted) setState(() => _frontCamera = next);
    } catch (_) {
      _snack('Could not switch camera.');
    }
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(msg)));
  }

  // ───────────────────────── helpers ─────────────────────────

  RemoteParticipant? get _agent {
    final room = _room;
    if (room == null) return null;
    final all = room.remoteParticipants.values;
    for (final p in all) {
      if (p.kind == ParticipantKind.AGENT) return p;
    }
    return all.isEmpty ? null : all.first;
  }

  LocalVideoTrack? get _localCameraTrack {
    final lp = _room?.localParticipant;
    if (lp == null) return null;
    for (final pub in lp.videoTrackPublications) {
      if (pub.source == TrackSource.camera && !pub.muted) {
        final t = pub.track;
        if (t is LocalVideoTrack) return t;
      }
    }
    return null;
  }

  String get _clock {
    final m = (_seconds ~/ 60).toString().padLeft(2, '0');
    final s = (_seconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  // ───────────────────────── build ─────────────────────────

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _phase != _Phase.live,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _confirmEnd();
      },
      child: Scaffold(
        backgroundColor: _kNight,
        body: _buildPhase(),
      ),
    );
  }

  Widget _buildPhase() {
    switch (_phase) {
      case _Phase.intro:
        return _buildIntro();
      case _Phase.connecting:
        return _buildConnecting();
      case _Phase.live:
        return _buildLive();
      case _Phase.ended:
        return _buildEnded();
      case _Phase.error:
        return _buildError();
    }
  }

  Widget _panel({
    required Widget top,
    required String title,
    required String message,
    required List<Widget> actions,
  }) {
    return SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              top,
              const SizedBox(height: 24),
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                message,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 15,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 28),
              ...actions,
            ],
          ),
        ),
      ),
    );
  }

  Widget _wideButton(String label, VoidCallback onPressed,
      {bool filled = true}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: SizedBox(
        width: double.infinity,
        height: 50,
        child: filled
            ? FilledButton(
                style: FilledButton.styleFrom(backgroundColor: _kGreen),
                onPressed: onPressed,
                child: Text(label),
              )
            : TextButton(
                onPressed: onPressed,
                child: Text(
                  label,
                  style: const TextStyle(color: Colors.white70),
                ),
              ),
      ),
    );
  }

  Widget _buildIntro() {
    return _panel(
      top: const _AgentBadge(speaking: false, size: 110),
      title: 'Talk to a farm expert',
      message:
          'Show your crop or field to the camera and ask your question out loud. '
          'The expert can see and hear you, and can answer in your language.',
      actions: [
        _wideButton('Start video call', _start),
        _wideButton('Not now', () => Navigator.of(context).pop(),
            filled: false),
      ],
    );
  }

  Widget _buildConnecting() {
    return _panel(
      top: const SizedBox(
        width: 56,
        height: 56,
        child: CircularProgressIndicator(color: _kLeaf, strokeWidth: 4),
      ),
      title: 'Connecting…',
      message: 'Setting up your call with the expert.',
      actions: const [],
    );
  }

  Widget _buildEnded() {
    return _panel(
      top: const Icon(Icons.check_circle, color: _kLeaf, size: 72),
      title: 'Call ended',
      message: _seconds > 0 ? 'Duration $_clock' : 'The call has finished.',
      actions: [
        _wideButton('Call again', _start),
        _wideButton('Close', () => Navigator.of(context).pop(),
            filled: false),
      ],
    );
  }

  Widget _buildError() {
    return _panel(
      top: const Icon(Icons.error_outline, color: Colors.orangeAccent, size: 72),
      title: 'Could not start the call',
      message: _error.isEmpty ? 'Something went wrong.' : _error,
      actions: [
        _wideButton('Try again', _start),
        _wideButton('Close', () => Navigator.of(context).pop(),
            filled: false),
      ],
    );
  }

  Widget _buildLive() {
    final track = _localCameraTrack;
    final agent = _agent;
    final speaking = agent?.isSpeaking ?? false;
    final caption = agent == null
        ? 'Waiting for the expert to join…'
        : (speaking ? 'Expert is speaking…' : 'Listening…');

    return Stack(
      fit: StackFit.expand,
      children: [
        if (track != null)
          VideoTrackRenderer(track, fit: VideoViewFit.cover)
        else
          const Center(
            child: Icon(Icons.videocam_off, color: Colors.white24, size: 80),
          ),
        Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Colors.black54, Colors.transparent, Colors.black87],
              stops: [0.0, 0.45, 1.0],
            ),
          ),
        ),
        SafeArea(
          child: Column(
            children: [
              _buildTopBar(),
              const SizedBox(height: 20),
              _AgentBadge(speaking: speaking, size: 88),
              const SizedBox(height: 10),
              Text(
                caption,
                style: const TextStyle(color: Colors.white, fontSize: 14),
              ),
              const Spacer(),
              _buildControls(),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildTopBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.black45,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: const BoxDecoration(
                    color: Colors.redAccent,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  _clock,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          const Spacer(),
          const Text(
            'KrishiMitra Expert',
            style: TextStyle(color: Colors.white70, fontSize: 13),
          ),
        ],
      ),
    );
  }

  Widget _buildControls() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _RoundButton(
            icon: _micOn ? Icons.mic : Icons.mic_off,
            label: _micOn ? 'Mute' : 'Unmute',
            active: _micOn,
            onTap: _toggleMic,
          ),
          _RoundButton(
            icon: _camOn ? Icons.videocam : Icons.videocam_off,
            label: _camOn ? 'Camera off' : 'Camera on',
            active: _camOn,
            onTap: _toggleCam,
          ),
          _RoundButton(
            icon: Icons.flip_camera_android,
            label: 'Flip',
            active: true,
            onTap: _flipCamera,
          ),
          _RoundButton(
            icon: Icons.call_end,
            label: 'End',
            active: true,
            background: Colors.red,
            onTap: _confirmEnd,
          ),
        ],
      ),
    );
  }
}

// ───────────────────────── small widgets ─────────────────────────

class _AgentBadge extends StatelessWidget {
  const _AgentBadge({required this.speaking, required this.size});

  final bool speaking;
  final double size;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      width: size,
      height: size,
      padding: EdgeInsets.all(speaking ? 6 : 3),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: speaking ? _kLeaf : Colors.white24,
          width: 3,
        ),
      ),
      child: DecoratedBox(
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          color: _kGreen,
        ),
        child: Center(
          child: Icon(Icons.agriculture, color: Colors.white, size: size * 0.45),
        ),
      ),
    );
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
    this.background,
  });

  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;
  final Color? background;

  @override
  Widget build(BuildContext context) {
    final bg = background ?? (active ? Colors.white24 : Colors.white);
    final fg = background != null
        ? Colors.white
        : (active ? Colors.white : Colors.black87);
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
              width: 58,
              height: 58,
              child: Icon(icon, color: fg, size: 26),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          label,
          style: const TextStyle(color: Colors.white70, fontSize: 11.5),
        ),
      ],
    );
  }
}