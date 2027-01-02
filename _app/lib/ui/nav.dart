/// Moving around the app: tabs, opening listings, sign-in, links.
library;

import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/app_state.dart';
import '../data/models.dart';
import 'auth.dart';
import 'detail.dart';
import 'web.dart';
import 'widgets.dart';

final navigatorKey = GlobalKey<NavigatorState>();
final messengerKey = GlobalKey<ScaffoldMessengerState>();

/// The selected bottom tab: 0 Home, 1 Explore, 2 Saved, 3 Tools, 4 Me.
final currentTab = ValueNotifier<int>(0);

void goTab(int i) {
  navigatorKey.currentState?.popUntil((r) => r.isFirst);
  currentTab.value = i;
}

class ExploreRequest {
  final String? cat, place, status, query;
  final bool focusSearch;
  const ExploreRequest({this.cat, this.place, this.status, this.query, this.focusSearch = false});
}

final exploreRequest = ValueNotifier<ExploreRequest?>(null);

void openExplore({String? cat, String? place, String? status, String? query, bool focusSearch = false}) {
  exploreRequest.value =
      ExploreRequest(cat: cat, place: place, status: status, query: query, focusSearch: focusSearch);
  goTab(1);
}

Future<void> openOpp(BuildContext context, Opp o) =>
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => DetailScreen(slug: o.slug)));

void openSlug(String slug) {
  final o = app.data.feed?.bySlug[slug];
  final ctx = navigatorKey.currentContext;
  if (o == null || ctx == null) return;
  openOpp(ctx, o);
}

Future<bool?> openSignIn(BuildContext context, {bool signUp = false}) => Navigator.of(context).push<bool>(
      MaterialPageRoute(fullscreenDialog: true, builder: (_) => signUp ? const SignUpScreen() : const SignInScreen()),
    );

/// Web pages open inside SWABUD, on the in-app web screen.
Future<void> openLink(BuildContext context, String url, {String? title}) async {
  final u = Uri.tryParse(url);
  if (u == null || !(u.scheme == 'http' || u.scheme == 'https')) {
    toast(context, 'This link can\'t be opened.');
    return;
  }
  await Navigator.of(context).push(MaterialPageRoute(builder: (_) => WebScreen(url: url, title: title)));
}

/// Social profiles open in their own app (Instagram, Facebook, LinkedIn...) when it is installed,
/// otherwise on the in-app web screen. Never in a browser.
Future<void> openSocial(BuildContext context, String url, String name) async {
  final u = Uri.tryParse(url);
  if (u == null) return;
  var opened = false;
  try {
    opened = await launchUrl(u, mode: LaunchMode.externalNonBrowserApplication);
  } catch (_) {}
  if (!opened && context.mounted) await openLink(context, url, title: name);
}

/// The last resort when the in-app message service can't be reached: the phone's email app.
Future<bool> emailFallback({required String subject, String body = ''}) async {
  final to = app.data.feed?.email ?? 'info@swabud.tech';
  final u = Uri(scheme: 'mailto', path: to, query: 'subject=${Uri.encodeComponent(subject)}&body=${Uri.encodeComponent(body)}');
  try {
    return await launchUrl(u);
  } catch (_) {
    return false;
  }
}

Future<T?> push<T>(BuildContext context, Widget screen, {bool dialog = false}) =>
    Navigator.of(context).push<T>(MaterialPageRoute(fullscreenDialog: dialog, builder: (_) => screen));

Future<void> toggleSave(BuildContext context, Opp o) async {
  tapFeedback();
  final saved = app.saved.toggle(o.slug);
  if (!saved) {
    toast(context, 'Removed from saved', action: 'Undo', onAction: () => app.saved.toggle(o.slug));
    return;
  }
  if (app.settings.reminders && !app.settings.askedNotifications) {
    app.settings.markAsked();
    await app.reminders.requestPermission();
    app.rescheduleReminders();
  }
  if (context.mounted) {
    toast(context, app.settings.reminders ? 'Saved. We\'ll remind you before it closes.' : 'Saved',
        action: 'View', onAction: () => goTab(2));
  }
}
