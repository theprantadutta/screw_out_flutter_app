/// Route paths (go_router). Every GoRoute also carries a `name` for
/// analytics screen views.
abstract final class AppRoutes {
  static const splash = '/';
  static const home = '/home';
  static const campaign = '/campaign';
  static const chapter = '/chapter/:chapter';
  static const play = '/play/:level';
  static const daily = '/daily';
  static const dailyPlay = '/daily/play';
  static const archive = '/daily/archive';
  static const archivePlay = '/daily/archive/:day';
  static const weekend = '/weekend';
  static const weekendPlay = '/weekend/:number';
  static const pro = '/pro';
  static const chapterComplete = '/chapter-complete/:chapter';
  static const themes = '/themes';
  static const settings = '/settings';
  static const licenses = '/licenses';
  static const debug = '/debug';
  static const leaderboard = '/leaderboard';
  static const league = '/league';
  static const record = '/record';

  static String chapterPath(int chapter) => '/chapter/$chapter';
  static String archivePlayPath(int dateKey) => '/daily/archive/$dateKey';
  static String weekendPlayPath(int number) => '/weekend/$number';
  static String proPath(String source) => '/pro?from=$source';
  static String playPath(int level) => '/play/$level';
  static String chapterCompletePath(int chapter) => '/chapter-complete/$chapter';
}
