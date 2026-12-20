import '../models/mesh_message.dart';

class MeshRouter {
  // One router shared by the whole app.
  static final MeshRouter shared = MeshRouter();

  // Stop the list of seen ids from growing forever.
  static const int _maxSeenIds = 1000;

  final Set<String> _seenMessageIds = {};

  // Returns true if this is a NEW message that should be processed.
  // Returns false for duplicates and for messages with no hops left.
  bool receive(MeshMessage message) {
    if (message.hopLimit < 0) return false;

    if (_seenMessageIds.contains(message.id)) {
      return false;
    }

    _seenMessageIds.add(message.id);

    // Forget the oldest id when the list gets too big.
    if (_seenMessageIds.length > _maxSeenIds) {
      _seenMessageIds.remove(_seenMessageIds.first);
    }

    return true;
  }

  // True if the message is addressed to this phone, or to everyone.
  bool isMessageForDevice(MeshMessage message, String deviceId) {
    if (message.isBroadcast) return true;

    return message.destinationId.toLowerCase() == deviceId.toLowerCase();
  }

  // True if this phone should pass the message on to others.
  //  - addressed to someone else -> pass it on
  //  - addressed to everyone     -> deliver it AND pass it on
  //  - addressed to me           -> do not pass it on
  // In every case, only if there are hops left.
  bool shouldForward(MeshMessage message, String deviceId) {
    if (message.hopLimit <= 0) return false;

    if (message.isBroadcast) return true;

    return !isMessageForDevice(message, deviceId);
  }

  // Returns the copy to pass on (with one less hop), or null.
  MeshMessage? prepareForward(MeshMessage message, String deviceId) {
    if (!shouldForward(message, deviceId)) {
      return null;
    }

    return message.forward();
  }

  List<String> simulateThreeDeviceRoute() {
    final logs = <String>[];

    final original = MeshMessage(
      id: 'SOS-001',
      senderId: 'A',
      destinationId: 'C',
      text: 'Emergency! Need assistance.',
      hopLimit: 5,
      timestamp: DateTime.now().millisecondsSinceEpoch,
    );

    final phoneB = MeshRouter();
    final phoneC = MeshRouter();

    logs.add('A creates a message for C.');

    final messageAtB = original.forward();

    if (phoneB.receive(messageAtB)) {
      logs.add('B receives and stores the message.');

      final messageAtC = messageAtB.forward();

      if (phoneC.receive(messageAtC)) {
        logs.add('C receives the message successfully.');
      } else {
        logs.add('C rejected the message.');
      }

      if (!phoneB.receive(messageAtB)) {
        logs.add('B rejects a duplicate message.');
      }
    }

    logs.add('Internet connection: not used.');

    return logs;
  }
}