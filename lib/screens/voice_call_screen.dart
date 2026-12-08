import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:livekit_client/livekit_client.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import '../services/livekit_token_service.dart';

const Color _kNight = Color(0xFF0B2A14);
const Color _kForest = Color(0xFF14411F);
const Color _kGreen = Color(0xFF2E7D32);
const Color _kLeaf = Color(0xFF8BC34A);
const Color _kRed = Color(0xFFD32F2F);

Color _a(Color c, double o) => c.withAlpha((o * 255).round());

enum _Phase { intro, connecting, live, ended, error }

/// Audio-only call with the AI crop expert.
/// [farmContext] is sent to the agent, so it already knows the diagnosis.
class VoiceCallScreen extends StatefulWidget {
  final Map<String, dynamic> farmContext;
  final String? topic;

  const VoiceCallScreen({
    Key? key,
    this.farmContext = const <String, dynamic>{},
    this.topic,
  }) : super(key: key);

  @override
  State<VoiceCallScreen> createState() => _VoiceCallScreenState();
}

class _VoiceCallScreenState extends State<VoiceCallScreen>
    with SingleTickerProviderStateMixin {
  _Phase _phase = _Phase.intro;
  Room? _room;
  EventsListener<RoomEvent>? _listener;
  Timer? _clock;
  Timer? _agentWait;
  int _attempt = 0;
  int _seconds = 0;
  bool _muted = false;
  bool _speaker = true;
  bool _agentHere = false;
  bool _agentSpeaking = false;
  bool _userSpeaking = false;
  bool _permissionBlocked = false;
  String _error = '';

  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1300),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _attempt++;
    _pulse.dispose();
    _cleanup();
    super.dispose();
  }

  // ───────────────────────── Call logic ─────────────────────────

  Future<void> _start() async {
    final id = ++_attempt;
    setState(() {
      _phase = _Phase.connecting;
      _error = '';
      _permissionBlocked = false;
      _seconds = 0;
      _muted = false;
      _agentHere = false;
      _agentSpeaking = false;
      _userSpeaking = false;
    });

    try {
      final mic = await Permission.microphone.request();
      if (id != _attempt || !mounted) return;
      if (!mic.isGranted) {
        _permissionBlocked = mic.isPermanentlyDenied;
        _fail(mic.isPermanentlyDenied
            ? 'Microphone is blocked. Allow it in app settings to talk to the expert.'
            : 'The microphone is needed to talk to the expert.');
        return;
      }

      final creds = await LiveKitTokenService.fetch(
        identity: 'farmer-${DateTime.now().millisecondsSinceEpoch}',
        name: 'Farmer',
        farmContext: widget.farmContext,
      );
      if (id != _attempt || !mounted) return;

      final room = Room();
      _room = room;
      _listener = room.createListener()
        ..on<ParticipantConnectedEvent>((e) {
          if (id == _attempt) _onAgentJoined();
        })
        ..on<ActiveSpeakersChangedEvent>((e) {
          if (id != _attempt || !mounted) return;
          final agent = e.speakers.any((p) => p is RemoteParticipant);
          final me = e.speakers.any((p) => p is LocalParticipant);
          if (agent != _agentSpeaking || me != _userSpeaking) {
            setState(() {
              _agentSpeaking = agent;
              _userSpeaking = me;
            });
          }
        })
        ..on<RoomDisconnectedEvent>((e) {
          if (id != _attempt) return;
          if (_phase == _Phase.live || _phase == _Phase.connecting) {
            _fail('The connection was lost.');
          }
        });

      await room.connect(creds.url, creds.token);
      if (id != _attempt || !mounted) return;

      await room.localParticipant?.setMicrophoneEnabled(true);
      try {
        await Hardware.instance.setSpeakerphoneOn(true);
      } catch (_) {}
      try {
        await WakelockPlus.enable();
      } catch (_) {}

      if (id != _attempt || !mounted) return;
      if (room.remoteParticipants.isNotEmpty) _onAgentJoined();

      _agentWait = Timer(const Duration(seconds: 25), () {
        if (id == _attempt && !_agentHere) {
          _fail('The expert did not join. Please try again in a moment.');
        }
      });
    } catch (e) {
      if (id != _attempt || !mounted) return;
      final text = '$e';
      _fail(text.contains('Instance of')
          ? 'Could not start the call. Check your internet and try again.'
          : text);
    }
  }

  void _onAgentJoined() {
    if (!mounted || _agentHere) return;
    _agentWait?.cancel();
    setState(() {
      _agentHere = true;
      _phase = _Phase.live;
    });
    _clock?.cancel();
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _seconds++);
    });
  }

  void _fail(String message) {
    _attempt++; // ignore anything still in flight
    _cleanup();
    if (!mounted) return;
    setState(() {
      _error = message;
      _phase = _Phase.error;
    });
  }

  Future<void> _hangUp({bool leave = false}) async {
    _attempt++;
    await _cleanup();
    if (!mounted) return;
    if (leave) {
      Navigator.of(context).pop();
    } else {
      setState(() => _phase = _Phase.ended);
    }
  }

  Future<void> _cleanup() async {
    _clock?.cancel();
    _agentWait?.cancel();
    final l = _listener;
    final r = _room;
    _listener = null;
    _room = null;
    try {
      await l?.dispose();
    } catch (_) {}
    try {
      await r?.disconnect();
      await r?.dispose();
    } catch (_) {}
    try {
      await WakelockPlus.disable();
    } catch (_) {}
  }

  Future<void> _toggleMute() async {
    final next = !_muted;
    setState(() => _muted = next);
    try {
      await _room?.localParticipant?.setMicrophoneEnabled(!next);
    } catch (_) {}
  }

  Future<void> _toggleSpeaker() async {
    final next = !_speaker;
    setState(() => _speaker = next);
    try {
      await Hardware.instance.setSpeakerphoneOn(next);
    } catch (_) {}
  }

  Future<void> _confirmEnd() async {
    final end = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('End the call?'),
        content: const Text('You will stop talking to the expert.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Stay')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('End call')),
        ],
      ),
    );
    if (end == true) _hangUp(leave: true);
  }

  // ───────────────────────── UI ─────────────────────────

  @override
  Widget build(BuildContext context) {
    final inCall = _phase == _Phase.live || _phase == _Phase.connecting;
    return PopScope(
      canPop: !inCall,
      onPopInvoked: (didPop) {
        if (!didPop) _confirmEnd();
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: Scaffold(
          backgroundColor: _kNight,
          body: Container(
            width: double.infinity,
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [_kForest, _kNight],
              ),
            ),
            child: SafeArea(
              child: Column(
                children: [
                  _topBar(inCall),
                  Expanded(child: _center()),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
                    child: _bottom(),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _topBar(bool inCall) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 16, 0),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.close_rounded, color: Colors.white),
            onPressed: () => inCall ? _confirmEnd() : Navigator.pop(context),
          ),
          const SizedBox(width: 4),
          if (widget.topic != null && widget.topic!.isNotEmpty)
            Flexible(
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: _a(Colors.white, 0.12),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.eco_rounded, size: 16, color: _kLeaf),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        widget.topic!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          const Spacer(),
          if (_phase == _Phase.live)
            Text(_fmt(_seconds),
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    fontFeatures: [FontFeature.tabularFigures()])),
        ],
      ),
    );
  }

  Widget _center() {
    String title;
    String subtitle;
    switch (_phase) {
      case _Phase.intro:
        title = 'Talk to the crop expert';
        subtitle = 'Voice call. Speak in Hindi or English.';
        break;
      case _Phase.connecting:
        title = 'Calling the expert…';
        subtitle = 'This can take a few seconds.';
        break;
      case _Phase.live:
        title = 'Krishi expert';
        if (_muted) {
          subtitle = 'Your microphone is off';
        } else if (_agentSpeaking) {
          subtitle = 'Expert is speaking…';
        } else if (_userSpeaking) {
          subtitle = 'Listening to you…';
        } else {
          subtitle = 'Go ahead, ask your question';
        }
        break;
      case _Phase.ended:
        title = 'Call ended';
        subtitle = 'Duration ${_fmt(_seconds)}';
        break;
      case _Phase.error:
        title = 'Could not connect';
        subtitle = _error;
        break;
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 28),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: MediaQuery.of(context).size.height * 0.55,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _avatar(),
            const SizedBox(height: 20),
            Text(title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 26,
                    fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
              child: Text(subtitle,
                  key: ValueKey(subtitle),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      color: _a(Colors.white, 0.8),
                      fontSize: 16,
                      height: 1.4)),
            ),
            if (_phase == _Phase.intro) ...[
              const SizedBox(height: 24),
              _knowsCard(),
            ],
          ],
        ),
      ),
    );
  }

  Widget _avatar() {
    final speaking = _phase == _Phase.live && _agentSpeaking;
    final calling = _phase == _Phase.connecting;
    return AnimatedBuilder(
      animation: _pulse,
      builder: (_, __) {
        final t = (speaking || calling) ? _pulse.value : 0.0;
        return SizedBox(
          width: 230,
          height: 230,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Container(
                width: 150 + 76 * t,
                height: 150 + 76 * t,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _a(_kLeaf, 0.08 + 0.08 * (1 - t)),
                ),
              ),
              Container(
                width: 150 + 34 * t,
                height: 150 + 34 * t,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _a(_kLeaf, 0.14),
                ),
              ),
              Container(
                width: 128,
                height: 128,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [_kGreen, _kLeaf],
                  ),
                  border: Border.all(color: _a(Colors.white, 0.5), width: 2),
                ),
                child: Icon(
                  _phase == _Phase.error
                      ? Icons.cloud_off_rounded
                      : Icons.support_agent_rounded,
                  size: 62,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  /// Shows the farmer what the expert already knows.
  Widget _knowsCard() {
    final c = widget.farmContext;
    final items = <String>[];
    final d = c['diagnosis'];
    if (d is Map) {
      final name = d['disease'] ?? d['common_name'];
      if (name != null) items.add('Your crop result: $name');
      items.add('Medicine, dose and organic options');
      items.add('How to stop it coming back');
    } else {
      items.add('No photo checked yet. You can still ask any crop question.');
    }
    if (c['location'] != null) items.add('Your location and today\'s weather');

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _a(Colors.white, 0.08),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _a(Colors.white, 0.14)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('The expert already knows',
              style: TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w800)),
          const SizedBox(height: 10),
          for (final i in items)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(top: 2),
                    child: Icon(Icons.check_circle_rounded,
                        size: 18, color: _kLeaf),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(i,
                        style: TextStyle(
                            color: _a(Colors.white, 0.9),
                            fontSize: 14.5,
                            height: 1.3)),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _bottom() {
    switch (_phase) {
      case _Phase.intro:
        return _wideButton(
            icon: Icons.call_rounded,
            label: 'Start call',
            color: _kLeaf,
            textColor: _kNight,
            onTap: _start);
      case _Phase.connecting:
        return _wideButton(
            icon: Icons.call_end_rounded,
            label: 'Cancel',
            color: _kRed,
            textColor: Colors.white,
            onTap: () => _hangUp(leave: true));
      case _Phase.live:
        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            _roundButton(
              icon: _muted ? Icons.mic_off_rounded : Icons.mic_rounded,
              label: _muted ? 'Unmute' : 'Mute',
              active: _muted,
              onTap: _toggleMute,
            ),
            _roundButton(
              icon: Icons.call_end_rounded,
              label: 'End',
              big: true,
              color: _kRed,
              onTap: () => _hangUp(),
            ),
            _roundButton(
              icon: _speaker
                  ? Icons.volume_up_rounded
                  : Icons.hearing_rounded,
              label: _speaker ? 'Speaker' : 'Earpiece',
              active: !_speaker,
              onTap: _toggleSpeaker,
            ),
          ],
        );
      case _Phase.ended:
        return Column(
          children: [
            _wideButton(
                icon: Icons.call_rounded,
                label: 'Call again',
                color: _kLeaf,
                textColor: _kNight,
                onTap: _start),
            const SizedBox(height: 10),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Back to my crop',
                  style: TextStyle(color: Colors.white, fontSize: 16)),
            ),
          ],
        );
      case _Phase.error:
        return Column(
          children: [
            _wideButton(
              icon: _permissionBlocked
                  ? Icons.settings_rounded
                  : Icons.refresh_rounded,
              label: _permissionBlocked ? 'Open settings' : 'Try again',
              color: _kLeaf,
              textColor: _kNight,
              onTap: _permissionBlocked ? openAppSettings : _start,
            ),
            const SizedBox(height: 10),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Close',
                  style: TextStyle(color: Colors.white, fontSize: 16)),
            ),
          ],
        );
    }
  }

  Widget _wideButton({
    required IconData icon,
    required String label,
    required Color color,
    required Color textColor,
    required VoidCallback onTap,
  }) {
    return SizedBox(
      width: double.infinity,
      height: 58,
      child: FilledButton.icon(
        onPressed: onTap,
        icon: Icon(icon),
        label: Text(label,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
        style: FilledButton.styleFrom(
          backgroundColor: color,
          foregroundColor: textColor,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        ),
      ),
    );
  }

  Widget _roundButton({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    bool active = false,
    bool big = false,
    Color? color,
  }) {
    final size = big ? 74.0 : 60.0;
    final bg = color ?? (active ? Colors.white : _a(Colors.white, 0.14));
    final fg = (color == null && active) ? _kNight : Colors.white;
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
              child: Icon(icon, color: fg, size: big ? 34 : 28),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(label,
            style: TextStyle(color: _a(Colors.white, 0.85), fontSize: 13)),
      ],
    );
  }

  String _fmt(int s) {
    final m = (s ~/ 60).toString().padLeft(2, '0');
    final r = (s % 60).toString().padLeft(2, '0');
    return '$m:$r';
  }
}