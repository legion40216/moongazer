import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Tracks whether the Tonight summary was dismissed from the home screen and
/// whether its notification has been opened. Kept for the current app session.
class TonightNotificationState {
  final bool dismissed;
  final bool unread;

  const TonightNotificationState({
    this.dismissed = false,
    this.unread = false,
  });
}

class TonightNotificationNotifier extends StateNotifier<TonightNotificationState> {
  TonightNotificationNotifier() : super(const TonightNotificationState());

  void dismiss() {
    state = const TonightNotificationState(dismissed: true, unread: true);
  }

  void markRead() {
    if (state.unread) {
      state = TonightNotificationState(
        dismissed: state.dismissed,
        unread: false,
      );
    }
  }
}

final tonightNotificationProvider = StateNotifierProvider<
    TonightNotificationNotifier, TonightNotificationState>(
  (ref) => TonightNotificationNotifier(),
);
