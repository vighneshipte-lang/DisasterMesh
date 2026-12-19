import 'package:flutter_test/flutter_test.dart';

import 'package:disaster_mesh/models/mesh_message.dart';
import 'package:disaster_mesh/routing/mesh_router.dart';

// Helper that builds a test message quickly.
MeshMessage makeMessage({
  String id = '1',
  String to = 'c',
  int hops = 5,
}) {
  return MeshMessage(
    id: id,
    senderId: 'a',
    destinationId: to,
    text: 'hi',
    hopLimit: hops,
    timestamp: 0,
  );
}

void main() {
  test('duplicate message is rejected', () {
    final router = MeshRouter();
    final msg = makeMessage();

    expect(router.receive(msg), true);
    expect(router.receive(msg), false);
  });

  test('message with no hops left is not forwarded', () {
    final router = MeshRouter();
    final msg = makeMessage(to: 'c', hops: 0);

    expect(router.shouldForward(msg, 'b'), false);
    expect(router.prepareForward(msg, 'b'), isNull);
  });

  test('message for me is accepted and not forwarded', () {
    final router = MeshRouter();
    final msg = makeMessage(to: 'b');

    expect(router.isMessageForDevice(msg, 'b'), true);
    expect(router.shouldForward(msg, 'b'), false);
  });

  test('message for someone else is forwarded with one less hop', () {
    final router = MeshRouter();
    final msg = makeMessage(to: 'c', hops: 5);

    expect(router.isMessageForDevice(msg, 'b'), false);

    final forwarded = router.prepareForward(msg, 'b');

    expect(forwarded, isNotNull);
    expect(forwarded!.hopLimit, 4);
  });

  test('broadcast is for me AND is forwarded', () {
    final router = MeshRouter();
    final msg = makeMessage(to: MeshMessage.broadcastId);

    expect(router.isMessageForDevice(msg, 'b'), true);
    expect(router.shouldForward(msg, 'b'), true);
  });

  test('ids are compared ignoring upper and lower case', () {
    final router = MeshRouter();
    final msg = makeMessage(to: 'DM-ABC123');

    expect(router.isMessageForDevice(msg, 'dm-abc123'), true);
  });

  test('toJson and fromJson give back the same message', () {
    final original = makeMessage(id: 'x1', to: 'c', hops: 3);
    final copy = MeshMessage.fromJson(original.toJson());

    expect(copy.id, original.id);
    expect(copy.senderId, original.senderId);
    expect(copy.destinationId, original.destinationId);
    expect(copy.text, original.text);
    expect(copy.hopLimit, original.hopLimit);
  });

  test('a broadcast travels from A through B to C', () {
    final routerB = MeshRouter();
    final routerC = MeshRouter();

    // A sends a broadcast. B receives it.
    final original = makeMessage(to: MeshMessage.broadcastId);
    expect(routerB.receive(original), true);

    // B passes it on.
    final atC = routerB.prepareForward(original, 'b');
    expect(atC, isNotNull);

    // C receives it and it is for C.
    expect(routerC.receive(atC!), true);
    expect(routerC.isMessageForDevice(atC, 'c'), true);

    // If the same message reaches B again, B rejects it.
    expect(routerB.receive(original), false);
  });
}