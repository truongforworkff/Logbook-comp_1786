import 'package:flutter_test/flutter_test.dart';
import 'package:eventa_user/features/chat/logic/event_invite.dart';

void main() {
  test('only the expected event scheme and sufficiently long opaque invitation are accepted', () {
    final token = 'a' * 64;
    final value = EventInvite.parse('eventa://event/event-123?invite=$token');
    expect(value?.eventId, 'event-123');
    expect(value?.token, token);
    final openLink = EventInvite.parse('eventa://event/event-123');
    expect(openLink?.eventId, 'event-123');
    expect(openLink?.token, isNull);
    for (final invalid in [
      'https://other.example/event/event-123?invite=$token',
      'eventa://event/a/b?invite=$token',
      'eventa://event/a?invite=short',
      'eventa://event/a%2Fb?invite=$token',
    ]) {
      expect(EventInvite.parse(invalid), isNull);
    }
  });
}
