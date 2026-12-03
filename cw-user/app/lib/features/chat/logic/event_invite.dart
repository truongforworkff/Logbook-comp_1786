class EventInvite {
  const EventInvite(this.eventId, this.token);
  final String eventId;
  final String? token;
  static EventInvite? parse(String text) {
    final uri = Uri.tryParse(text.trim());
    if (uri == null ||
        uri.scheme != 'eventa' ||
        uri.host != 'event' ||
        uri.pathSegments.length != 1) {
      return null;
    }
    final id = uri.pathSegments.single;
    final token = uri.queryParameters['invite'];
    if (id.isEmpty ||
        id.contains('/') ||
        (token != null &&
            (token.length < 32 ||
                token.length > 128 ||
                !RegExp(r'^[a-zA-Z0-9-]+$').hasMatch(token)))) {
      return null;
    }
    return EventInvite(id, token);
  }
}
