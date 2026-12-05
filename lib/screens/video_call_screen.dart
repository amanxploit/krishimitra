import 'dart:async';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';

import '../services/field_context_service.dart';
import '../services/gemini_plant_service.dart';
import '../services/livekit_token_service.dart';
import '../theme/app_theme.dart';

enum _Phase { intro, connecting, live, ended, error }

/// Live video call with the AI farming expert.
class VideoCallScreen extends StatefulWidget {
  const VideoCallScreen({Key? key}) : super(key: key);

  @override
  State<VideoCallScreen> createState() => _VideoCallScreenState();
}

class _VideoCallScreenState extends State<VideoCallScreen> {
  _Phase _phase = _Phase.intro;

  Room? _room;
  EventsListener<RoomEvent>? _events;
  Timer? _clock;
  Duration _elapsed = Duration.zero;

  bool _micOn = true;
  bool _camOn = true;
  bool _frontCamera = false; // back camera is better for showing crops

  String _errorMessage = '';
  bool _errorNeedsSettings = false;

  @override
  void dispose() {
    unawaited(_teardown());
    super.dispose();
  }

  // ───────────────────────── Call control ─────────────────────────

  Future<Map<String, dynamic>> _farmContext() async {
    try {
      final loc = await LocationService.getCurrentLocation()
          .timeout(const Duration(seconds: 4));
      return {
        'label': loc.fullLabel,
        'state': loc.state,
        'latitude': loc.latitude,
        'longitude': loc.longitude,
      };
    } catch (_) {
      return {}; // the call still works without location
    }
  }

  Future<void> _start() async {
    if (_phase == _Phase.connecting) return;
    setState(() {
      _phase = _Phase.connecting;
      _errorMessage = '';
      _errorNeedsSettings = false;
    });

    try {
      final statuses =
          await [Permission.microphone, Permission.camera].request();
      final mic = statuses[Permission.microphone];
      final cam = statuses[Permission.camera];

      if (mic == null || !mic.isGranted) {
        await _fail(
          'The microphone is needed so the expert can hear you.',
          settings: mic?.isPermanentlyDenied ?? false,
        );
        return;
      }
      final cameraAllowed = cam?.isGranted ?? false;

      final creds = await LiveKitTokenService.fetch(
        identity: 'farmer-${DateTime.now().millisecondsSinceEpoch}',
        farmContext: await _farmContext(),
      );
      if (!mounted) return;

      final room = Room(
        roomOptions: const RoomOptions(
          adaptiveStream: true,
          dynacast: true,
          defaultCameraCaptureOptions:
              CameraCaptureOptions(cameraPosition: CameraPosition.back),
        ),
      );
      _room = room;
      room.addListener(_refresh);
      _events = room.createListener()..listen(_onEvent);

      await room.connect(creds.url, creds.token);
      if (!mounted) return;

      await room.localParticipant?.setMicrophoneEnabled(true);
      if (cameraAllowed) {
        await room.localParticipant?.setCameraEnabled(true);
      }
      try {
        await Hardware.instance.setSpeakerphoneOn(true);
      } catch (_) {}
      WakelockPlus.enable();

      _clock?.cancel();
      _elapsed = Duration.zero;
      _clock = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) return;
        setState(() => _elapsed += const Duration(seconds: 1));
      });

      setState(() {
        _micOn = true;
        _camOn = cameraAllowed;
        _frontCamera = false;
        _phase = _Phase.live;
      });
    } on CallException catch (e) {
      await _fail(e.message);
    } catch (_) {
      await _fail('Could not start the call. Check your internet and try again.');
    }
  }

  Future<void> _fail(String message, {bool settings = false}) async {
    await _teardown();
    if (!mounted) return;
    setState(() {
      _errorMessage = message;
      _errorNeedsSettings = settings;
      _phase = _Phase.error;
    });
  }

  Future<void> _endCall() async {
    await _teardown();
    if (!mounted) return;
    setState(() => _phase = _Phase.ended);
  }

  Future<void> _teardown() async {
    _clock?.cancel();
    _clock = null;

    final room = _room;
    final events = _events;
    _room = null;
    _events = null;

    room?.removeListener(_refresh);
    try {
      await events?.dispose();
      await room?.disconnect();
      await room?.dispose();
    } catch (_) {}
    WakelockPlus.disable();
  }

  void _onEvent(RoomEvent event) {
    if (!mounted) return;
    if (event is RoomDisconnectedEvent && _phase == _Phase.live) {
      _endCall();
      return;
    }
    _refresh();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  Future<void> _confirmEnd() async {
    final end = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('End the call?'),
        content: const Text('The expert will stop listening.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Stay'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: Colors.red[700]),
            child: const Text('End call'),
          ),
        ],
      ),
    );
    if (end == true) _endCall();
  }

  // ───────────────────────── In-call actions ─────────────────────────

  Future<void> _toggleMic() async {
    final lp = _room?.localParticipant;
    if (lp == null) return;
    final next = !_micOn;
    try {
      await lp.setMicrophoneEnabled(next);
      if (mounted) setState(() => _micOn = next);
    } catch (_) {
      _snack('Could not change the microphone.');
    }
  }

  Future<void> _toggleCamera() async {
    final lp = _room?.localParticipant;
    if (lp == null) return;
    final next = !_camOn;

    if (next && !await Permission.camera.isGranted) {
      final status = await Permission.camera.request();
      if (!status.isGranted) {
        _snack('Allow the camera in settings to show your crop.');
        return;
      }
    }
    try {
      await lp.setCameraEnabled(next);
      if (mounted) setState(() => _camOn = next);
    } catch (_) {
      _snack('Could not change the camera.');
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
      _snack('Could not switch the camera.');
    }
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
      ));
  }

  // ───────────────────────── Room helpers ─────────────────────────

  RemoteParticipant? get _agent {
    final room = _room;
    if (room == null) return null;
    final remotes = room.remoteParticipants.values;
    for (final p in remotes) {
      if (p.kind == ParticipantKind.AGENT) return p;
    }
    return remotes.isEmpty ? null : remotes.first;
  }

  LocalVideoTrack? get _localCameraTrack {
    final pubs = _room?.localParticipant?.videoTrackPublications;
    if (pubs == null) return null;
    for (final p in pubs) {
      final t = p.track;
      if (t != null && !p.muted) return t;
    }
    return null;
  }

  String get _clockText {
    final m = _elapsed.inMinutes.toString().padLeft(2, '0');
    final s = (_elapsed.inSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  // ───────────────────────── UI ─────────────────────────

  @override
  Widget build(BuildContext context) {
    return AppTheme.wrap(
      PopScope(
        canPop: _phase != _Phase.live,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _confirmEnd();
        },
        child: switch (_phase) {
          _Phase.intro => _buildIntro(),
          _Phase.connecting => _buildConnecting(),
          _Phase.live => _buildLive(),
          _Phase.ended => _buildEnded(),
          _Phase.error => _buildError(),
        },
      ),
    );
  }

  // ── Before the call ──

  Widget _buildIntro() {
    const questions = [
      (Icons.bug_report_outlined, 'What is eating the leaves of my crop?'),
      (Icons.water_drop_outlined, 'Does my field need water today?'),
      (Icons.science_outlined, 'Which fertilizer should I use now?'),
      (Icons.grass_rounded, 'When is the right time to harvest?'),
    ];

    return Scaffold(
      appBar: AppBar(title: const Text('Talk to an expert')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppColors.deep,
              borderRadius: BorderRadius.circular(24),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Show your farm.\nAsk anything.',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 24,
                          height: 1.15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Point your camera at the crop and talk. '
                        'The expert sees what you see and answers by voice.',
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.78),
                          fontSize: 14.5,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Container(
                  width: 72,
                  height: 72,
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.videocam_rounded,
                      size: 38, color: AppColors.primary),
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          const Text(
            'You can ask things like',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: AppColors.ink,
            ),
          ),
          const SizedBox(height: 10),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (int i = 0; i < questions.length; i++) ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 13),
                    child: Row(
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: AppColors.tint,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(questions[i].$1,
                              size: 20, color: AppColors.primary),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            questions[i].$2,
                            style: const TextStyle(
                              fontSize: 14.5,
                              height: 1.3,
                              color: AppColors.ink,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (i < questions.length - 1)
                    const Divider(height: 1, indent: 64, color: AppColors.line),
                ],
              ],
            ),
          ),
          const SizedBox(height: 22),
          const Text(
            'For the best answer',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: AppColors.ink,
            ),
          ),
          const SizedBox(height: 10),
          _tip(Icons.wb_sunny_outlined, 'Use daylight and hold the phone steady.'),
          _tip(Icons.center_focus_strong_outlined,
              'Move close to the leaf or fruit that has the problem.'),
          _tip(Icons.volume_up_outlined,
              'Speak slowly and pause so the expert can reply.'),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton.icon(
            onPressed: _start,
            icon: const Icon(Icons.videocam_rounded),
            label: const Text('Start video call'),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primary,
              minimumSize: const Size.fromHeight(56),
              textStyle:
                  const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14)),
            ),
          ),
        ),
      ),
    );
  }

  Widget _tip(IconData icon, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: AppColors.green[700]),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 14,
                color: Colors.green[800],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Connecting ──

  Widget _buildConnecting() {
    return Scaffold(
      backgroundColor: AppColors.deep,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const _AgentAvatar(speaking: false, size: 110),
            const SizedBox(height: 28),
            const SizedBox(
              width: 28,
              height: 28,
              child: CircularProgressIndicator(
                strokeWidth: 3,
                color: AppColors.gold,
              ),
            ),
            const SizedBox(height: 18),
            const Text(
              'Calling the expert…',
              style: TextStyle(
                color: Colors.white,
                fontSize: 19,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 28),
            TextButton(
              onPressed: () async {
                await _teardown();
                if (mounted) setState(() => _phase = _Phase.intro);
              },
              child: const Text(
                'Cancel',
                style: TextStyle(color: Colors.white70),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── In the call ──

  Widget _buildLive() {
    final agent = _agent;
    final agentSpeaking = agent?.isSpeaking ?? false;
    final youSpeaking = _micOn && (_room?.localParticipant?.isSpeaking ?? false);
    final video = _camOn ? _localCameraTrack : null;

    final status = agent == null
        ? 'Connecting to expert…'
        : agentSpeaking
            ? 'Expert is speaking'
            : youSpeaking
                ? 'Listening to you…'
                : 'Waiting for expert response…';

    return Scaffold(
      backgroundColor: AppColors.deep,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Your camera fills the screen so the expert and you see the same view.
          if (video != null)
            VideoTrackRenderer(video, fit: VideoViewFit.cover)
          else
            Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _AgentAvatar(speaking: agentSpeaking, size: 130),
                  const SizedBox(height: 18),
                  Text(
                    _camOn ? 'Starting camera…' : 'Camera is off',
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.7),
                      fontSize: 15,
                    ),
                  ),
                ],
              ),
            ),

          // Soft shading so text and buttons stay readable on any video.
          IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black.withOpacity(0.55),
                    Colors.transparent,
                    Colors.transparent,
                    Colors.black.withOpacity(0.7),
                  ],
                  stops: const [0, 0.25, 0.65, 1],
                ),
              ),
            ),
          ),

          SafeArea(
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              if (video != null)
                                _AgentAvatar(speaking: agentSpeaking, size: 40)
                              else
                                const Icon(Icons.eco_rounded,
                                    color: AppColors.gold, size: 30),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'KrishiMitra Expert',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w800,
                                        fontSize: 16,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      status,
                                      style: TextStyle(
                                        color: agentSpeaking
                                            ? AppColors.gold
                                            : Colors.white70,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(width: 10),
                    Container(
                      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                      decoration: BoxDecoration(
                        color: Colors.black.withOpacity(0.45),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.schedule,
                            color: Colors.white70,
                            size: 16,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            _clockText,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const Spacer(),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 22),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _RoundButton(
                      icon: _micOn
                          ? Icons.mic_rounded
                          : Icons.mic_off_rounded,
                      label: _micOn ? 'Mute' : 'Unmute',
                      active: _micOn,
                      onTap: _toggleMic,
                    ),
                    _RoundButton(
                      icon: _camOn
                          ? Icons.videocam_rounded
                          : Icons.videocam_off_rounded,
                      label: _camOn ? 'Camera' : 'Camera off',
                      active: _camOn,
                      onTap: _toggleCamera,
                    ),
                    _RoundButton(
                      icon: Icons.cameraswitch_rounded,
                      label: 'Flip',
                      active: true,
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
        ],
      ),
    );
  }

  // ── After the call ──

  Widget _buildEnded() {
    return Scaffold(
      appBar: AppBar(title: const Text('Call ended')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 92,
                height: 92,
                decoration: BoxDecoration(
                  color: AppColors.tint,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.check_rounded,
                    size: 48, color: AppColors.primary),
              ),
              const SizedBox(height: 18),
              Text(
                'Call ended',
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: AppColors.ink,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                _clockText,
                style: const TextStyle(
                  fontSize: 14.5,
                  color: AppColors.muted,
                ),
              ),
              const SizedBox(height: 26),
              FilledButton.icon(
                onPressed: _start,
                icon: const Icon(Icons.videocam_rounded),
                label: const Text('Start again'),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  minimumSize: const Size(200, 50),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                ),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Close'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildError() {
    return Scaffold(
      appBar: AppBar(title: const Text('Call failed')),
      body: Column(
        children: [
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.cloud_off_rounded, size: 64, color: Colors.red),
                const SizedBox(height: 16),
                Text(
                  _errorMessage,
                  style: TextStyle(color: Colors.red[700]),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                if (_errorNeedsSettings)
                  FilledButton.icon(
                    onPressed: openAppSettings,
                    icon: const Icon(Icons.settings_rounded),
                    label: const Text('Open settings'),
                  )
                else
                  FilledButton(
                    onPressed: _start,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                    ),
                    child: const Text('Try again'),
                  ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _MetaPill({required String text, required Color color}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(iconDataFromColor(color), size: 16, color: color),
          const SizedBox(width: 6),
          Text(text,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
        ],
      ),
    );
  }

  IconData _iconDataFromColor(Color color) {
    if (color == Colors.orange) return Icons.bug_report_outlined;
    if (color == Colors.blue) return Icons.water_drop_outlined;
    return Icons.eco_rounded;
  }

  Widget _categoryChip({required String label, required bool selected, required VoidCallback onTap}) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) => onTap(),
        selectedColor: Colors.green[100],
        labelStyle: TextStyle(
          color: selected ? Colors.green[800] : Colors.green[600],
          fontWeight: selected ? FontWeight.bold : FontWeight.normal,
        ),
        backgroundColor: Colors.green[50],
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: selected ? Colors.green[700]! : Colors.green[300]!),
        ),
      ),
    );
  }
}
