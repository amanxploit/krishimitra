import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:livekit_client/livekit_client.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../services/livekit_token_service.dart';
import '../theme/app_theme.dart';

class VideoCallScreen extends StatefulWidget {
  const VideoCallScreen({Key? key}) : super(key: key);

  @override
  State<VideoCallScreen> createState() => _VideoCallScreenState();
}

class _VideoCallScreenState extends State<VideoCallScreen> {
  bool _isCalling = false;
  bool _isConnected = false;
  bool _isDemoMode = false;
  bool _callEndedByUser = false;

  String _agentName = 'KrishiMitra Agent';
  String _agentStatus = 'Available';
  bool _agentAvailable = true;

  int _callDuration = 0;
  bool _micOn = true;
  bool _cameraOn = true;
  Timer? _durationTimer;

  Room? _room;
  RemoteParticipant? _remoteParticipant;
  RemoteVideoTrack? _remoteVideoTrack;
  LocalVideoTrack? _localVideoTrack;
  LocalAudioTrack? _localAudioTrack;

  EventsListener<RoomEvent>? _listener;

  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _checkAgentAvailability();
  }

  @override
  void dispose() {
    _durationTimer?.cancel();
    _listener?.cancelAll();
    _leaveCall();
    WakelockPlus.disable();
    super.dispose();
  }

  void _checkAgentAvailability() async {
    await Future.delayed(const Duration(seconds: 1));
    if (!mounted) return;
    setState(() {
      _agentAvailable = true;
      _agentStatus = 'Online';
    });
  }

  void _startCall() {
    if (!_agentAvailable) return;
    setState(() {
      _isCalling = true;
      _isConnected = false;
      _callDuration = 0;
      _errorMessage = null;
      _callEndedByUser = false;
    });
    _connectToRoom();
  }

  Future<void> _connectToRoom() async {
    try {
      final credentials = await LiveKitTokenService.fetch(
        identity: 'farmer_${DateTime.now().millisecondsSinceEpoch}',
        name: 'Farmer',
        farmContext: {'purpose': 'crop_advisory'},
      );

      await _joinLiveKitRoom(credentials.url, credentials.token);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isDemoMode = true;
        _isConnected = true;
        _isCalling = false;
      });
      _startDurationTimer();
    }
  }

  Future<void> _joinLiveKitRoom(String url, String token) async {
    try {
      await _requestPermissions();

      final localVideoTrack = await LocalVideoTrack.createCameraTrack();
      LocalAudioTrack? localAudioTrack;
      try {
        localAudioTrack = await LocalAudioTrack.create();
        await localAudioTrack.startCapture();
        debugPrint('Local audio track created and started');
      } catch (e) {
        debugPrint('Failed to create/start audio track: $e');
      }

      if (!mounted) {
        await localVideoTrack.dispose();
        await localAudioTrack?.dispose();
        return;
      }

      final room = Room();
      _room = room;
      _localVideoTrack = localVideoTrack;
      _localAudioTrack = localAudioTrack;

      _listener = room.createListener();

      _listener!.on<RoomDisconnectedEvent>((event) {
        if (!mounted) return;
        setState(() {
          _isConnected = false;
          _errorMessage = 'Disconnected from agent.';
        });
      });

      _listener!.on<ParticipantConnectedEvent>((event) {
        if (!mounted) return;
        final participant = event.participant;
        setState(() {
          _remoteParticipant = participant;
          _agentName = participant.identity.isNotEmpty
              ? participant.identity
              : 'Agriculture Expert';
          _agentStatus = 'Connected';
        });
        for (final publication in participant.trackPublications.values) {
          if (publication.track is RemoteVideoTrack) {
            setState(() {
              _remoteVideoTrack = publication.track as RemoteVideoTrack;
            });
          }
        }
      });

      _listener!.on<ParticipantDisconnectedEvent>((event) {
        if (!mounted) return;
        setState(() {
          _isConnected = false;
          _errorMessage = 'Agent left the call.';
        });
      });

      _listener!.on<TrackSubscribedEvent>((event) {
        if (!mounted) return;
        final track = event.track;
        final participant = event.participant;
        final localIdentity = room.localParticipant?.identity;
        if (track is RemoteVideoTrack &&
            participant.identity != localIdentity) {
          setState(() {
            _remoteVideoTrack = track;
            _remoteParticipant = participant;
          });
        }
      });

      _listener!.on<TrackPublishedEvent>((event) {
        if (!mounted) return;
        final publication = event.publication;
        final participant = event.participant;
        final localIdentity = room.localParticipant?.identity;
        if (participant.identity != localIdentity &&
            publication.track is RemoteVideoTrack) {
          setState(() {
            _remoteVideoTrack = publication.track as RemoteVideoTrack;
            _remoteParticipant = participant;
          });
        }
      });

      await room.connect(url, token);

      try {
        await room.localParticipant?.publishVideoTrack(localVideoTrack);
      } catch (e) {
        debugPrint('Failed to publish video: $e');
      }
      try {
        await room.localParticipant?.publishAudioTrack(localAudioTrack!);
      } catch (e) {
        debugPrint('Failed to publish audio: $e');
      }

      if (!mounted) return;
      setState(() {
        _isCalling = false;
        _isConnected = true;
      });
      _startDurationTimer();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isDemoMode = true;
        _isConnected = true;
        _isCalling = false;
      });
      _startDurationTimer();
    }
  }

  Future<void> _requestPermissions() async {
    await Permission.camera.request();
    await Permission.microphone.request();
  }

  Future<void> _simulateCallConnection() async {
    await Future.delayed(const Duration(seconds: 3));
    if (!mounted) return;
    setState(() {
      _isCalling = false;
      _isConnected = true;
    });
    _startDurationTimer();
  }

  void _startDurationTimer() {
    _durationTimer?.cancel();
    _durationTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) {
        _durationTimer?.cancel();
        return;
      }
      setState(() => _callDuration++);
    });
  }

  void _endCall() {
    setState(() {
      _callEndedByUser = true;
      _isCalling = false;
      _isConnected = false;
    });
    _durationTimer?.cancel();
    _leaveCall();
    WakelockPlus.disable();
  }

  Future<void> _leaveCall() async {
    try {
      await _localVideoTrack?.dispose();
      await _localAudioTrack?.dispose();
      await _room?.disconnect();
    } catch (_) {}
    _room = null;
    _remoteParticipant = null;
    _remoteVideoTrack = null;
    _localVideoTrack = null;
    _localAudioTrack = null;
  }

  void _toggleMic() {
    setState(() => _micOn = !_micOn);
    _room?.localParticipant?.setMicrophoneEnabled(_micOn);
  }

  void _toggleCamera() {
    setState(() => _cameraOn = !_cameraOn);
    _room?.localParticipant?.setCameraEnabled(_cameraOn);
  }

  String _formatDuration(int seconds) {
    final m = seconds ~/ 60;
    final s = seconds % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return AppTheme.wrap(
      Scaffold(
        backgroundColor: AppColors.deep,
        appBar: AppBar(
          title: Text(
            'Talk to Agent',
            style: const TextStyle(fontWeight: FontWeight.w800, color: Colors.white),
          ),
          backgroundColor: AppColors.deep,
          foregroundColor: Colors.white,
          elevation: 0,
          centerTitle: true,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: _isConnected ? () => _showEndConfirm() : () => Navigator.pop(context),
          ),
          actions: [
            if (_isConnected && _isDemoMode)
              const Padding(
                padding: EdgeInsets.only(right: 12),
                child: Chip(
                  label: Text('Demo',
                      style: TextStyle(fontSize: 11, color: Colors.white)),
                  backgroundColor: Colors.orange,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              ),
          ],
        ),
        body: Column(
          children: [
            Expanded(
              child: _isConnected
                  ? _videoCallView()
                  : _isCalling
                      ? _connectingView()
                      : _idleView(),
            ),
            _bottomControls(),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  void _showEndConfirm() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('End call?'),
        content: const Text('Are you sure you want to end the video call?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('No'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.pop(ctx);
              Navigator.pop(context);
            },
            child: const Text('Yes'),
          ),
        ],
      ),
    );
  }

  Widget _idleView() {
    return SingleChildScrollView(
      child: Column(
        children: [
          const SizedBox(height: 40),
          Container(
            width: 120,
            height: 120,
            decoration: BoxDecoration(
              color: AppColors.tint,
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.primary, width: 3),
            ),
            child: const Icon(Icons.person_rounded, size: 56, color: AppColors.primary),
          ),
          const SizedBox(height: 24),
          Text(
            _agentName,
            style: const TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'AI Agriculture Expert',
            style: const TextStyle(
              fontSize: 16,
              color: AppColors.gold,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: AppColors.primary.withOpacity(0.2),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppColors.primary.withOpacity(0.5)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.circle, size: 10, color: Colors.green),
                const SizedBox(width: 8),
                Text(
                  'Online • $_agentStatus',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 40),
          const Text(
            'Start a video call with an agriculture expert.\nGet real-time advice on your crops.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white70,
              fontSize: 15,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 24),
          if (_errorMessage != null) ...[
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 24),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.red[900]?.withOpacity(0.2),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.red[700]!),
              ),
              child: Text(
                _errorMessage!,
                style: const TextStyle(color: Colors.white, fontSize: 13),
                textAlign: TextAlign.center,
              ),
            ),
            const SizedBox(height: 16),
          ],
          SizedBox(
            width: 220,
            height: 56,
            child: FilledButton.icon(
              onPressed: _agentAvailable ? _startCall : null,
              icon: const Icon(Icons.video_call_rounded, size: 24),
              label: const Text(
                'Start Video Call',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
            ),
          ),
          if (!_agentAvailable) ...[
            const SizedBox(height: 12),
            const Text(
              'Agent is currently offline. Try again later.',
              style: TextStyle(color: Colors.white54, fontSize: 14),
            ),
          ],
        ],
      ),
    );
  }

  Widget _connectingView() {
    return Column(
      children: [
        const SizedBox(height: 40),
        Container(
          width: 100,
          height: 100,
          decoration: BoxDecoration(
            color: AppColors.tint,
            shape: BoxShape.circle,
          ),
          child: const CircularProgressIndicator(
            strokeWidth: 4,
            color: AppColors.primary,
          ),
        ),
        const SizedBox(height: 24),
        Text(
          _isDemoMode ? 'Starting demo call…' : 'Connecting to $_agentName...',
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'Please wait while we connect you',
          style: TextStyle(color: Colors.white70, fontSize: 15),
        ),
        const SizedBox(height: 40),
        SizedBox(
          width: 200,
          height: 52,
          child: OutlinedButton.icon(
            onPressed: () {
              setState(() {
                _isCalling = false;
                _errorMessage = null;
              });
            },
            icon: const Icon(Icons.call_end, color: Colors.white70),
            label: const Text(
              'Cancel',
              style: TextStyle(color: Colors.white70, fontSize: 16),
            ),
            style: OutlinedButton.styleFrom(
              side: const BorderSide(color: Colors.white38),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _videoCallView() {
    return Expanded(
      child: Container(
        width: double.infinity,
        color: Colors.black,
        child: Stack(
          children: [
            if (_remoteVideoTrack != null)
              VideoTrackRenderer(
                _remoteVideoTrack!,
                fit: VideoViewFit.cover,
              )
            else
              Container(
                color: Colors.black,
                child: const Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.videocam_off, size: 64, color: Colors.white38),
                      SizedBox(height: 12),
                      Text('Agent connected (audio only)',
                          style: TextStyle(color: Colors.white38)),
                    ],
                  ),
                ),
              ),

            if (_localVideoTrack != null)
              Positioned(
                bottom: 120,
                right: 16,
                child: Container(
                  width: 120,
                  height: 160,
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.3),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: _cameraOn ? Colors.green : Colors.grey,
                      width: 2,
                    ),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: VideoTrackRenderer(
                      _localVideoTrack!,
                      fit: VideoViewFit.cover,
                    ),
                  ),
                ),
              ),

            Positioned(
              bottom: 80,
              left: 0,
              right: 0,
              child: Column(
                children: [
                  Text(
                    _agentName,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                  if (_isDemoMode)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.orange.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: Colors.orange),
                      ),
                      child: const Text(
                        'Demo mode - no AI voice',
                        style: TextStyle(
                          color: Colors.orange,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                ],
              ),
            ),

            Positioned(
              bottom: 40,
              left: 0,
              right: 0,
              child: Text(
                _formatDuration(_callDuration),
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppColors.gold,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _bottomControls() {
    if (!_isConnected) return const SizedBox.shrink();

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _controlButton(
          icon: _micOn ? Icons.mic_rounded : Icons.mic_off_rounded,
          label: _micOn ? 'Mute' : 'Unmute',
          active: !_micOn,
          onPressed: _toggleMic,
        ),
        const SizedBox(width: 24),
        _controlButton(
          icon: _cameraOn ? Icons.videocam_rounded : Icons.videocam_off_rounded,
          label: _cameraOn ? 'Cam Off' : 'Cam On',
          active: !_cameraOn,
          onPressed: _toggleCamera,
        ),
        const SizedBox(width: 24),
        _controlButton(
          icon: Icons.call_end,
          label: 'End Call',
          active: true,
          onPressed: _endCall,
          danger: true,
        ),
      ],
    );
  }

  Widget _controlButton({
    required IconData icon,
    required String label,
    required bool active,
    required VoidCallback onPressed,
    bool danger = false,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 56,
          height: 56,
          decoration: BoxDecoration(
            color: danger
                ? Colors.red[800]
                : (active ? AppColors.primary : AppColors.tint),
            shape: BoxShape.circle,
          ),
          child: IconButton(
            icon: Icon(icon, color: danger ? Colors.white : AppColors.primary, size: 24),
            onPressed: onPressed,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          label,
          style: const TextStyle(
            color: Colors.white70,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}
