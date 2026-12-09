/// App-wide feel switches, kept in AppState and read by small widgets that
/// cannot depend on Provider.
class AppFeedback {
  AppFeedback._();
  static bool haptics = true;
  static bool sounds = false;
}
