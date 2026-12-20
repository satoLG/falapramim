void listen({
  required Future<void> Function(String code) exchange,
  required Future<void> Function(String session) recover,
  required bool Function() signedIn,
}) {}

bool isInstalledWebApp() => false;
