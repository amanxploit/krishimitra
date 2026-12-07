import 'dart:async';

import 'package:flutter/material.dart';
import 'package:livekit_client/livekit_client.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../services/livekit_token_service.dart';
import '../theme/app_theme.dart';

/// Agent / Video Call screen.
/// Connects the farmer with an agriculture expert via LiveKit video call.
/// Supports text chat with AI agent in demo mode (LiveKit data messaging
/// not available in livekit_client 2.15.0).
class VideoCallScreen extends StatefulWidget {
  const VideoCallScreen({Key? key}) : super(key: key);

  @override
  State<VideoCallScreen> createState() => _VideoCallScreenState();
}

class _VideoCallScreenState extends State<VideoCallScreen> {
  // Call state
  bool _isCalling = false;
  bool _isConnected = false;
  bool _isDemoMode = true; // Start in demo mode since LiveKit data msg not available
  bool _callEndedByUser = false;

  // Agent info
  String _agentName = 'KrishiMitra Agent';
  String _agentStatus = 'Available';
  bool _agentAvailable = true;

  // Call controls
  int _callDuration = 0;
  bool _micOn = true;
  bool _cameraOn = true;
  Timer? _durationTimer;

  // LiveKit
  Room? _room;
  RemoteParticipant? _remoteParticipant;
  RemoteVideoTrack? _remoteVideoTrack;
  LocalVideoTrack? _localVideoTrack;
  LocalAudioTrack? _localAudioTrack;

  // Chat
  final List<Map<String, String>> _messages = [];
  final TextEditingController _messageController = TextEditingController();

  // Event listener
  EventsListener<RoomEvent>? _listener;

  // Error
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _checkAgentAvailability();
    _addAgentMessage(
      'Namaste! Main KrishiMitra Agent bol raha hoon. Main aapke kisi bhi krishi sambandhi sawal ka jawab de sakta hoon. Kripya apna sawal likhein.',
    );
  }

  @override
  void dispose() {
    _durationTimer?.cancel();
    _listener?.cancelAll();
    _leaveCall();
    WakelockPlus.disable();
    _messageController.dispose();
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
      _addSystemMessage('Demo mode - connect to LiveKit for real agent video');
      _startDurationTimer();
    }
  }

  Future<void> _joinLiveKitRoom(String url, String token) async {
    try {
      // Request permissions
      await _requestPermissions();

      // Create local video and audio tracks
      final localVideoTrack = await LocalVideoTrack.createCameraTrack();
      final localAudioTrack = await LocalAudioTrack.create();

      if (!mounted) {
        await localVideoTrack.dispose();
        await localAudioTrack.dispose();
        return;
      }

      final room = Room();
      _room = room;
      _localVideoTrack = localVideoTrack;
      _localAudioTrack = localAudioTrack;

      // Set up event listener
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
        });
        _addSystemMessage('${_agentName} joined the call');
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

      // Connect to the room
      await room.connect(url, token);

      // Publish local tracks
      try {
        await room.localParticipant?.publishVideoTrack(localVideoTrack);
      } catch (e) {
        debugPrint('Failed to publish video track: $e');
      }
      try {
        await room.localParticipant?.publishAudioTrack(localAudioTrack);
      } catch (e) {
        debugPrint('Failed to publish audio track: $e');
      }

      if (!mounted) return;
      setState(() {
        _isCalling = false;
        _isConnected = true;
      });
      _startDurationTimer();
      _addSystemMessage('Connected to LiveKit room');
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isDemoMode = true;
        _isConnected = true;
        _isCalling = false;
      });
      _addSystemMessage('Demo mode - LiveKit connection failed');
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
    _addAgentMessage(
      'Namaste! Main KrishiMitra Agent bol raha hoon. Main aapke kisi bhi krishi sambandhi sawal ka jawab de sakta hoon.',
    );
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

  void _addSystemMessage(String text) {
    setState(() {
      _messages.add({'sender': 'System', 'text': text, 'type': 'system'});
    });
  }

  void _addAgentMessage(String text) {
    setState(() {
      _messages.add({'sender': 'KrishiMitra Agent', 'text': text, 'type': 'agent'});
    });
  }

  void _addChatMessage(String sender, String text, bool isMe) {
    setState(() {
      _messages.add({
        'sender': sender,
        'text': text,
        'type': isMe ? 'me' : 'agent',
      });
    });
  }

  void _sendMessage() {
    final text = _messageController.text.trim();
    if (text.isEmpty) return;

    _messageController.clear();
    _addChatMessage('You', text, true);

    // Agent responds with smart agriculture knowledge
    Future.delayed(const Duration(milliseconds: 800), () {
      if (mounted) {
        _addAgentMessage(_getAgentResponse(text));
      }
    });
  }

  String _getAgentResponse(String message) {
    final msg = message.toLowerCase();

    // Greetings
    if (msg.contains('namaste') ||
        msg.contains('hello') ||
        msg.contains('hi') ||
        msg.contains('namaskar')) {
      return 'Namaste! Main KrishiMitra Agent hoon. Main aapke kisi bhi krishi sambandhi sawal ka jawab de sakta hoon. Aapke kiske bare mein jaanna chahte hain?';
    }

    // Soil
    if (msg.contains('soil') ||
        msg.contains('मिट्टी') ||
        msg.contains('नमी') ||
        msg.contains('water') ||
        msg.contains('पानी') ||
        msg.contains('irrigation') ||
        msg.contains('सिंचाई') ||
        msg.contains('dry') ||
        msg.contains('सूखी')) {
      return 'Mitti ki nami ke baare mein jaanne ke liye, aap sensor dashboard check karein. Wahan aapko real-time soil moisture percentage milegi. Agar mitti suki hai (<30%), toh kripya apne khet ko seene.dain.';
    }

    // Weather
    if (msg.contains('weather') ||
        msg.contains('मौसम') ||
        msg.contains('temperature') ||
        msg.contains('तापमान') ||
        msg.contains('rain') ||
        msg.contains('बारिश') ||
        msg.contains('hot') ||
        msg.contains('garmi')) {
      return 'Mausam ki jankari ke liye, aap home screen par real-time weather check karein. Wahan aapko temperature, humidity, aur conditions milengi.';
    }

    // Market prices
    if (msg.contains('price') ||
        msg.contains('कीमत') ||
        msg.contains('market') ||
        msg.contains('मंडी') ||
        msg.contains('crop') ||
        msg.contains('फसल') ||
        msg.contains('rate') ||
        msg.contains('दाम')) {
      return 'Fasal ki keematon ke liye, aap market prices screen check karein. Wahan aapko real-time mandi bhav milega.';
    }

    // Farming tips
    if (msg.contains('tips') ||
        msg.contains('सलाह') ||
        msg.contains('advice') ||
        msg.contains('सुझाव') ||
        msg.contains('help') ||
        msg.contains('मदद')) {
      return 'Krishi tips ke liye, aap farming tips screen check karein. Wahan aapko soil health, water management, crop protection, aur government schemes ki tips milegi.';
    }

    // Plant disease
    if (msg.contains('disease') ||
        msg.contains('बीमारी') ||
        msg.contains('pest') ||
        msg.contains('कीट') ||
        msg.contains('check crop') ||
        msg.contains('पत्ता')) {
      return 'Plant disease check karne ke liye, aap "Check crop" screen par jaayein. Wahan aap leaf ka photo uthaakar AI se treatment advice le sakte hain.';
    }

    // Agent introduction
    if (msg.contains('who are you') ||
        msg.contains('आप कौन हैं') ||
        msg.contains('agent') ||
        msg.contains('एजेंट')) {
      return 'Main KrishiMitra AI Agent hoon. Main aapko krishi se sambandhi jankari de sakta hoon jaise soil moisture, weather, market prices, aur farming tips.';
    }

    // Thank you
    if (msg.contains('thank') ||
        msg.contains('धन्यवाद') ||
        msg.contains('thanks') ||
        msg.contains('शुक्रिया')) {
      return 'Dhanyawad! Main hamesha aapki krishi sambandhi madad ke liye taiyar hoon.';
    }

    // Goodbye
    if (msg.contains('bye') ||
        msg.contains('अलविदा') ||
        msg.contains('goodbye') ||
        msg.contains('चलो')) {
      return 'Alvida! Phir milenge. KrishiMitra app use karne ke liye dhanyawad.';
    }

    // Default response
    return 'Main samajh nahi paya. Kripya isse alawa sawal poochein jaise: "Soil moisture kaisa hai?", "Weather kaisa hai?", "Market price kya hai?", ya "Krishi tips dein."';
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
            if (_isConnected)
              Switch(
                value: _soundAlertsEnabled,
                onChanged: (_) => _toggleSound(),
                activeColor: AppColors.primary,
              ),
          ],
        ),
        body: Column(
          children: [
            Expanded(
              child: _isConnected
                  ? _chatView()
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
            'Start a chat or video call with an agriculture expert.\nGet real-time advice on your crops.',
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
                'Start Chat / Video Call',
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

  Widget _chatView() {
    return Column(
      children: [
        // Chat messages list
        Expanded(
          child: _messages.isEmpty
              ? const Center(
                  child: Text(
                    'No messages yet. Start a conversation!',
                    style: TextStyle(color: Colors.white70),
                  ),
                )
              : ListView.builder(
                  reverse: true,
                  padding: const EdgeInsets.all(12),
                  itemCount: _messages.length,
                  itemBuilder: (context, index) {
                    final msg = _messages[_messages.length - 1 - index];
                    final isMe = msg['type'] == 'me';
                    final isAgent = msg['type'] == 'agent';
                    final isSystem = msg['type'] == 'system';

                    return Align(
                      alignment: isMe
                          ? Alignment.centerRight
                          : Alignment.centerLeft,
                      child: Container(
                        margin: const EdgeInsets.symmetric(
                          vertical: 4,
                          horizontal: 8,
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        constraints: BoxConstraints(
                          maxWidth: MediaQuery.of(context).size.width * 0.80,
                        ),
                        decoration: BoxDecoration(
                          color: isMe
                              ? AppColors.primary
                              : isAgent
                                  ? AppColors.deep
                                  : Colors.grey[800],
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (!isMe) ...[
                              Text(
                                msg['sender'] ?? '',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: isAgent
                                      ? AppColors.gold
                                      : Colors.grey[400],
                                ),
                              ),
                              const SizedBox(height: 2),
                            ],
                            Text(
                              msg['text'] ?? '',
                              style: const TextStyle(
                                fontSize: 14,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
        // Message input
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.black.withOpacity(0.3),
            border: Border(top: BorderSide(color: Colors.white12)),
          ),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _messageController,
                  style: const TextStyle(color: Colors.white),
                  decoration: InputDecoration(
                    hintText: 'Type your question in Hindi or English...',
                    hintStyle: TextStyle(color: Colors.white54),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(24),
                      borderSide: BorderSide(color: Colors.white24),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(24),
                      borderSide: BorderSide(color: Colors.white24),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(24),
                      borderSide: BorderSide(color: AppColors.primary),
                    ),
                    filled: true,
                    fillColor: Colors.white.withOpacity(0.05),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                  ),
                  onSubmitted: (_) => _sendMessage(),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(24),
                ),
                child: IconButton(
                  icon: const Icon(Icons.send, color: Colors.white),
                  onPressed: _sendMessage,
                ),
              ),
            ],
          ),
        ),
      ],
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
        const SizedBox(width: 16),
        _controlButton(
          icon: _cameraOn ? Icons.videocam_rounded : Icons.videocam_off_rounded,
          label: _cameraOn ? 'Cam Off' : 'Cam On',
          active: !_cameraOn,
          onPressed: _toggleCamera,
        ),
        const SizedBox(width: 16),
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

  void _toggleSound() {
    // Placeholder for sound toggle
  }

  bool _soundAlertsEnabled = true;
}
