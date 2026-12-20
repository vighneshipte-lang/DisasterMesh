import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/mesh_message.dart';
import '../routing/mesh_router.dart';
import 'ble_gatt_service.dart';
import 'message_storage_service.dart';
import 'profile_service.dart';

class MessageReceptionService {
  static StreamSubscription<Map<String, dynamic>>? _subscription;

  // Contact names indexed by permanent DisasterMesh ID.
  static final Map<String, String> _contactNames = {};

  // Maps Android Bluetooth addresses to permanent DisasterMesh IDs.
  static final Map<String, String> _peerDeviceIds = {};

  // Temporary fallback for the currently active conversation.
  static String? _activePeerId;

  // This phone's own permanent ID (lowercase).
  static String _myDeviceId = '';

  // Messages that must be passed on to other phones.
  // The relay service (next step) will send these.
  static final List<MeshMessage> pendingForward = [];

  static bool get isListening => _subscription != null;

  static void registerPeer({
    required String peerId,
    required String contactName,
  }) {
    final normalizedId = peerId.toLowerCase();

    _contactNames[normalizedId] = contactName;
    _activePeerId = normalizedId;

    debugPrint(
      'DisasterMesh: Active peer registered: $normalizedId ($contactName)',
    );
  }

  // Process identity received from another phone.
  static void _registerRemoteIdentity(Map<String, dynamic> event) {
    final senderAddress =
        event['senderAddress']?.toString().toLowerCase() ?? '';

    final deviceId = event['deviceId']?.toString().trim() ?? '';

    final contactName = event['name']?.toString().trim() ?? '';

    if (senderAddress.isEmpty ||
        deviceId.isEmpty ||
        contactName.isEmpty) {
      debugPrint('DisasterMesh: Invalid peer identity event');
      return;
    }

    final normalizedDeviceId = deviceId.toLowerCase();

    // Associate the Bluetooth address with the permanent app ID.
    _peerDeviceIds[senderAddress] = normalizedDeviceId;

    // Store the contact name using the permanent app ID.
    _contactNames[normalizedDeviceId] = contactName;

    debugPrint(
      'DisasterMesh: Peer identity registered: '
      '$contactName ($normalizedDeviceId)',
    );

    debugPrint(
      'DisasterMesh: Bluetooth address $senderAddress '
      'mapped to $normalizedDeviceId',
    );
  }

  // Old behaviour: the incoming text is plain text, not a MeshMessage.
  static Future<void> _savePlainTextMessage(
    String senderAddress,
    String text,
  ) async {
    // Resolve the sender's permanent DisasterMesh ID.
    final senderDeviceId = _peerDeviceIds[senderAddress];

    // Use permanent ID whenever identity is available.
    final conversationId =
        senderDeviceId ?? _activePeerId ?? senderAddress;

    final contactName = _contactNames[conversationId] ?? 'Nearby device';

    debugPrint('DisasterMesh: Plain text from $senderAddress');
    debugPrint('DisasterMesh: Saving under: $conversationId');

    await MessageStorageService.saveMessage(
      conversationId: conversationId,
      contactName: contactName,
      senderId: senderDeviceId ?? senderAddress,
      senderName: contactName,
      text: text,
      timestamp: DateTime.now().millisecondsSinceEpoch,
      isMe: false,
    );
  }

  // New behaviour: the incoming text is a MeshMessage.
  static Future<void> _handleMeshMessage(MeshMessage message) async {
    final senderId = message.senderId.toLowerCase();

    // 1. Ignore my own messages that come back to me.
    if (senderId == _myDeviceId) {
      debugPrint('DisasterMesh: Ignored my own message ${message.id}');
      return;
    }

    // 2. Ignore duplicates and messages with no hops left.
    if (!MeshRouter.shared.receive(message)) {
      debugPrint('DisasterMesh: Dropped duplicate/expired ${message.id}');
      return;
    }

    // 3. If the message is for me (or for everyone), save it.
    if (MeshRouter.shared.isMessageForDevice(message, _myDeviceId)) {
      final contactName = message.senderName.isNotEmpty
          ? message.senderName
          : (_contactNames[senderId] ?? 'Nearby device');

      _contactNames[senderId] = contactName;

      // Save under the REAL sender, not the phone that passed it on.
      await MessageStorageService.saveMessage(
        conversationId: senderId,
        contactName: contactName,
        senderId: senderId,
        senderName: contactName,
        text: message.text,
        timestamp: DateTime.now().millisecondsSinceEpoch,
        isMe: false,
      );

      debugPrint('DisasterMesh: Saved message ${message.id} from $senderId');
    }

    // 4. If it must travel further, put a copy in the forward list.
    final forwardCopy =
        MeshRouter.shared.prepareForward(message, _myDeviceId);

    if (forwardCopy != null) {
      pendingForward.add(forwardCopy);

      debugPrint(
        'DisasterMesh: Queued ${message.id} to forward '
        '(hops left: ${forwardCopy.hopLimit})',
      );
    }
  }

  static Future<void> start() async {
    if (_subscription != null) {
      debugPrint('DisasterMesh: Reception listener already active');
      return;
    }

    debugPrint('DisasterMesh: Starting message reception listener');

    // Remember this phone's own ID.
    _myDeviceId = (await ProfileService.getDeviceId()).toLowerCase();

    _subscription = BleGattService.receivedMessageEvents.listen(
      (event) async {
        try {
          // Handle identity events separately from messages.
          if (event['eventType'] == 'peer_identity') {
            _registerRemoteIdentity(event);
            return;
          }

          final senderAddress =
              event['senderAddress']?.toString().toLowerCase() ?? '';

          final rawMessage = event['message']?.toString() ?? '';

          if (senderAddress.isEmpty || rawMessage.isEmpty) {
            debugPrint('DisasterMesh: Invalid incoming message');
            return;
          }

          // Try to read it as a MeshMessage.
          MeshMessage? meshMessage;

          try {
            meshMessage = MeshMessage.fromJson(rawMessage);
          } catch (_) {
            // Not a MeshMessage, so it is old plain text.
            meshMessage = null;
          }

          if (meshMessage == null) {
            await _savePlainTextMessage(senderAddress, rawMessage);
          } else {
            await _handleMeshMessage(meshMessage);
          }
        } catch (e, stackTrace) {
          debugPrint('DisasterMesh: Message reception error: $e');
          debugPrintStack(stackTrace: stackTrace);
        }
      },
      onError: (error) {
        debugPrint('DisasterMesh: BLE message stream error: $error');
      },
      onDone: () {
        debugPrint('DisasterMesh: Message reception stream closed');
        _subscription = null;
      },
    );
  }

  static Future<void> stop() async {
    await _subscription?.cancel();
    _subscription = null;

    debugPrint('DisasterMesh: Reception listener stopped');
  }
}