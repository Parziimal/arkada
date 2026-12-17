// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Arkada';

  @override
  String get email => 'Email';

  @override
  String get smsCode => 'SMS code';

  @override
  String get verify => 'Verify';

  @override
  String get demoAccounts => 'Demo accounts (tap to sign in)';

  @override
  String get errorInvalidCredentials =>
      'Couldn\'t sign in to the demo account.';

  @override
  String get errorInvalidCode => 'The code is wrong.';

  @override
  String get errorInvalidPhone => 'Invalid phone number.';

  @override
  String errorUnknown(Object message) {
    return 'Something went wrong: $message';
  }

  @override
  String get profileSetupTitle => 'Create your profile';

  @override
  String get displayName => 'Your name';

  @override
  String get continueBtn => 'Continue';

  @override
  String get choosePhoto => 'Choose photo';

  @override
  String get mapModeWalking => 'Walking';

  @override
  String get mapModeDriving => 'Driving';

  @override
  String get ghostMode => 'Ghost mode';

  @override
  String get ghostModeOn => 'Ghost mode is on — nobody sees you';

  @override
  String get ghostOffNow => 'Ghost mode is off — friends can see you again';

  @override
  String get ghostModeDesc =>
      'When on, your location is never sent. Friends see nothing.';

  @override
  String get ghostTimed => 'Timed ghost mode';

  @override
  String get ghostTimedDesc =>
      'Hide for an hour or until morning; sharing turns back on by itself';

  @override
  String ghostUntil(String time) {
    return 'until $time';
  }

  @override
  String get ghostTimedTitle => 'Hide for how long?';

  @override
  String get ghostFor1h => '1 hour';

  @override
  String get ghostFor3h => '3 hours';

  @override
  String ghostForMorning(String time) {
    return 'Until morning ($time)';
  }

  @override
  String get ghostForOff => 'Until I turn it off';

  @override
  String get ghostTimedNote =>
      'When the time is up, sharing turns back on: right away if Arkada is open, otherwise when you next open it.';

  @override
  String get friends => 'Friends';

  @override
  String get meetups => 'Meetups';

  @override
  String get settings => 'Settings';

  @override
  String get goToFriend => 'Go to them';

  @override
  String updatedAgo(Object time) {
    return 'Updated $time';
  }

  @override
  String get locationMocked =>
      '⚠️ Location not verified: a mock location app may be on';

  @override
  String get justNow => 'just now';

  @override
  String minutesAgo(Object n) {
    return '$n min ago';
  }

  @override
  String hoursAgo(Object n) {
    return '$n h ago';
  }

  @override
  String distanceAway(Object distance) {
    return '$distance away';
  }

  @override
  String get locationHidden => 'Location not shared with you';

  @override
  String get incomingRequests => 'Friend requests';

  @override
  String get outgoingRequests => 'Sent requests';

  @override
  String get accept => 'Accept';

  @override
  String get decline => 'Decline';

  @override
  String get cancel => 'Cancel';

  @override
  String get addFriend => 'Add friend';

  @override
  String get searchHint => 'Email or phone number';

  @override
  String get search => 'Search';

  @override
  String get sendRequest => 'Send request';

  @override
  String get requestSent =>
      'Request sent. They must accept before anyone sees a location.';

  @override
  String get requestAccepted => 'You are now friends!';

  @override
  String get alreadyFriends => 'You are already friends.';

  @override
  String get cannotAddSelf => 'You can\'t add yourself.';

  @override
  String get noResults => 'No user found.';

  @override
  String get noFriends =>
      'No friends yet. Add someone with their email or phone.';

  @override
  String get removeFriend => 'Remove friend';

  @override
  String removeFriendConfirm(Object name) {
    return 'Remove $name from your friends? You will stop seeing each other.';
  }

  @override
  String get whoSeesMe => 'Who sees my location';

  @override
  String get whoSeesMeDesc =>
      'Turn off a friend to stop sharing your location with only them.';

  @override
  String get sharingOn => 'Can see you';

  @override
  String get sharingOff => 'Hidden from them';

  @override
  String get sharingApprox => 'Sees only your area';

  @override
  String get approxToggle => 'Area only (~1 km)';

  @override
  String get approxToggleDesc =>
      'Sees a roughly 1 km area instead of your exact spot.';

  @override
  String get approxShown => '📍 approximate, ~1 km';

  @override
  String get whoSeesMeGhost =>
      'Ghost mode is on: currently nobody sees your location.';

  @override
  String get language => 'Language';

  @override
  String get turkish => 'Türkçe';

  @override
  String get english => 'English';

  @override
  String get signOut => 'Sign out';

  @override
  String get profile => 'Profile';

  @override
  String get backgroundSharing => 'Share in background';

  @override
  String get backgroundSharingDesc =>
      'Keep sharing while the app is in the background. A notification shows while sharing (Android).';

  @override
  String get batteryOptTitle => 'Battery saver may stop sharing';

  @override
  String get batteryOptDesc => 'Exempt Arkada from battery restrictions';

  @override
  String get batteryOptRestricted =>
      'Your phone restricts Arkada in the background, so sharing stops when you leave the app.';

  @override
  String get batteryGuideTitle => 'Keep sharing in the background';

  @override
  String get batteryGuideIntro =>
      'To save battery, some phones close apps running in the background. So that friends keep seeing you:';

  @override
  String get batteryGuideStep =>
      'App info → Battery → Unrestricted (on some phones: \"Don\'t optimize\").';

  @override
  String get batteryGuideXiaomi =>
      'Xiaomi, Redmi, POCO: Settings → Apps → Arkada → turn on Autostart; Battery saver → No restrictions.';

  @override
  String get batteryGuideSamsung =>
      'Samsung: Settings → Battery → Background usage limits → remove Arkada from Sleeping apps, or add it to Never sleeping apps.';

  @override
  String get batteryGuideHuawei =>
      'Huawei, Honor: Settings → Battery → App launch → Arkada → Manage manually, and turn on all three options.';

  @override
  String get batteryGuideOppo =>
      'OPPO, realme, OnePlus: Settings → Battery → Arkada → Allow background activity.';

  @override
  String get batteryGuideVivo =>
      'vivo: Settings → Battery → High background power consumption → turn on Arkada.';

  @override
  String get batteryGuideSwipe =>
      'Don\'t swipe Arkada away from recent apps: that stops sharing until you open it again.';

  @override
  String get batteryGuideMore => 'Steps for other phones: dontkillmyapp.com';

  @override
  String get batteryGuideOpen => 'Open settings';

  @override
  String permissionStatus(Object status) {
    return 'Location permission: $status';
  }

  @override
  String get permAlways => 'Always';

  @override
  String get permWhileInUse => 'While using the app';

  @override
  String get permDenied => 'Denied';

  @override
  String get permServiceOff => 'Location services are off';

  @override
  String get openSettings => 'Open settings';

  @override
  String get permTitle => 'Share your location with friends';

  @override
  String get permBody =>
      'Arkada shows your location on the map only to friends you have accepted. You can hide from everyone with ghost mode or from a single friend in settings at any time.';

  @override
  String get permBackgroundTitle => 'Share while the app is closed?';

  @override
  String get permBackgroundBody =>
      'So friends can find you when you are not looking at the app, allow location \"All the time\". Updates slow down when you are not moving to save battery. You can turn this off anytime. While sharing, a small notification stays in the status bar, so notification permission is requested too.';

  @override
  String get allow => 'Allow';

  @override
  String get notNow => 'Not now';

  @override
  String get permNeeded =>
      'Location permission is needed to see yourself on the map.';

  @override
  String get notifTitle => 'Arkada is sharing your location';

  @override
  String get notifText =>
      'Only your accepted friends can see it. Turn on ghost mode to stop.';

  @override
  String navTitle(Object name) {
    return 'To $name';
  }

  @override
  String get remaining => 'Remaining';

  @override
  String get eta => 'ETA';

  @override
  String get arrived => 'You\'ve arrived!';

  @override
  String get approximateRoute =>
      'Approximate straight line (add an OpenRouteService key for real roads)';

  @override
  String get recalculating => 'Calculating route…';

  @override
  String get walking => 'Walking';

  @override
  String get driving => 'Driving';

  @override
  String get endNavigation => 'End';

  @override
  String get navStart => 'Start';

  @override
  String get navRecenter => 'Re-centre';

  @override
  String get navFollowRoute => 'Follow the route';

  @override
  String approxSteps(String count) {
    return '≈ $count steps';
  }

  @override
  String navWalkedSteps(String count) {
    return 'You\'ve walked ≈ $count steps';
  }

  @override
  String get waitingLocation => 'Waiting for locations…';

  @override
  String get targetLocationUnknown =>
      'Their location is not available right now.';

  @override
  String get createMeetup => 'Create meetup point';

  @override
  String get meetupTitle => 'Title';

  @override
  String get meetupTitleHint => 'e.g. Coffee ☕';

  @override
  String get duration => 'Ends after';

  @override
  String hoursShort(Object n) {
    return '$n h';
  }

  @override
  String get inviteFriends => 'Invite friends';

  @override
  String get create => 'Create';

  @override
  String get meetupCreated => 'Meetup created, invitations sent.';

  @override
  String invitedBy(Object name) {
    return 'Invited by $name';
  }

  @override
  String get endMeetup => 'End meetup';

  @override
  String get endMeetupConfirm =>
      'End this meetup? The pin disappears for everyone.';

  @override
  String get participants => 'Participants';

  @override
  String get statusInvited => 'Invited';

  @override
  String get statusAccepted => 'Coming';

  @override
  String get statusDeclined => 'Declined';

  @override
  String get getDirections => 'Get directions';

  @override
  String get noMeetups =>
      'No active meetups. Long-press the map to create one.';

  @override
  String expiresIn(Object time) {
    return 'Ends in $time';
  }

  @override
  String get arrivedShort => 'Arrived';

  @override
  String get noEta => 'No info yet';

  @override
  String get selectAtLeastOne => 'Select at least one friend.';

  @override
  String get you => 'You';

  @override
  String demoBanner(Object mode) {
    return 'Demo: $mode';
  }

  @override
  String get retry => 'Retry';

  @override
  String get close => 'Close';

  @override
  String get save => 'Save';

  @override
  String get ok => 'OK';

  @override
  String meetupPin(Object title) {
    return 'Meetup: $title';
  }

  @override
  String get details => 'Details';

  @override
  String get myLocation => 'My location';

  @override
  String pendingInvites(Object n) {
    return '$n invitation(s)';
  }

  @override
  String lastUploaded(Object time) {
    return 'Last shared $time';
  }

  @override
  String get backgroundActive => 'Background sharing active';

  @override
  String get about => 'About';

  @override
  String get mapAttribution =>
      'Map: OpenFreeMap © OpenMapTiles, data © OpenStreetMap contributors. Building heights: GHSL © EU/JRC (CC BY 4.0). Place search: Photon (komoot)';

  @override
  String get deleteAccount => 'Delete my account';

  @override
  String get deleteAccountDesc =>
      'Permanently deletes your profile, location, friendships and meetups.';

  @override
  String get deleteAccountConfirmTitle => 'Delete your account?';

  @override
  String get deleteAccountConfirmBody =>
      'Your profile, last location, friendships (on both sides), friend requests and the meetups you created will be permanently deleted, and you will leave the meetups you were invited to. This cannot be undone.';

  @override
  String get deleteAccountConfirmBtn => 'Delete permanently';

  @override
  String get deletingAccount => 'Deleting your account…';

  @override
  String get accountDeleted => 'Your account has been deleted.';

  @override
  String get deleteAccountReauthTitle => 'Confirm it\'s you first';

  @override
  String get deleteAccountReauthBody =>
      'For your security, we need to confirm it\'s you before your account is deleted. You don\'t need to sign out.';

  @override
  String get reauthTitle => 'Confirm it\'s you';

  @override
  String reauthIntroEmail(String email) {
    return 'We\'ll email a one-time link to $email. Open it on this phone: you\'ll come back here and can continue deleting your account.';
  }

  @override
  String reauthIntroPhone(String phone) {
    return 'We\'ll text a one-time code to $phone.';
  }

  @override
  String get reauthSendLink => 'Send link';

  @override
  String get reauthSendCode => 'Send code';

  @override
  String get reauthNoTarget =>
      'This account has no email address or phone number to confirm with. Sign out, sign back in and tap “Delete my account” again.';

  @override
  String reauthLinkSent(String email) {
    return 'We emailed a confirmation link to $email.';
  }

  @override
  String get reauthLinkHelp =>
      'Open the email on this phone and tap the link. You stay signed in; nothing is deleted until you confirm again.';

  @override
  String deleteAccountFailed(Object message) {
    return 'Your account could not be deleted: $message';
  }

  @override
  String get emailNotVerified =>
      'Email not verified: friends can\'t find you by email yet.';

  @override
  String get sendVerification => 'Send link';

  @override
  String verificationSent(Object email) {
    return 'Verification email sent to $email.';
  }

  @override
  String get iVerified => 'I verified';

  @override
  String get emailVerifiedNow => 'Email verified. Friends can now find you.';

  @override
  String get stillNotVerified =>
      'Not verified yet. Tap the link in the email first.';

  @override
  String get searchPrivacyNote =>
      'Only people who know your exact email or phone number can find you.';

  @override
  String get noConnection => 'no internet connection';

  @override
  String get consentTitle => 'Before you start';

  @override
  String get consentIntro =>
      'Arkada shares your location only with friends you choose. In short:';

  @override
  String get consentLocation =>
      'While sharing is on, your friends see your latest location. No location history is kept.';

  @override
  String get consentWho =>
      'Only friends you accept can see it. Hide any time with ghost mode.';

  @override
  String get consentAbroad =>
      'Your data is stored on Google Firebase servers outside Turkey. For directions, the start and end points are sent to OpenRouteService; for place search, the search text and an approximate area are sent to Photon (komoot).';

  @override
  String get consentDelete =>
      'Settings → Delete my account erases all your data.';

  @override
  String get consentAge => 'I am 13 or older.';

  @override
  String get consentAccept =>
      'I explicitly consent to my location and profile being processed as described above and transferred to servers abroad.';

  @override
  String get consentContinue => 'I agree';

  @override
  String get consentDecline => 'I don\'t agree, sign out';

  @override
  String get privacyPolicy => 'Privacy policy';

  @override
  String get readPrivacyPolicy => 'Read the full privacy policy';

  @override
  String get privacyContactFallback =>
      'the developer contact address on the app\'s store page';

  @override
  String get block => 'Block';

  @override
  String blockConfirmTitle(Object name) {
    return 'Block $name?';
  }

  @override
  String get blockConfirmBody =>
      'Your friendship and any requests between you are removed. They can\'t send you requests or see your location, and their meetup invites are hidden. You can undo this in Settings → Blocked people.';

  @override
  String blocked(Object name) {
    return '$name blocked.';
  }

  @override
  String get report => 'Report';

  @override
  String reportTitle(Object name) {
    return 'Report $name';
  }

  @override
  String get reportReasonSpam => 'Spam or fake account';

  @override
  String get reportReasonInappropriate => 'Inappropriate name or photo';

  @override
  String get reportReasonHarassment => 'Harassment or bothering me';

  @override
  String get reportReasonOther => 'Something else';

  @override
  String get reportNote => 'Details (optional)';

  @override
  String get reportAlsoBlock => 'Also block this person';

  @override
  String get reportSend => 'Send';

  @override
  String get reportSent => 'Thanks, your report was sent. We\'ll review it.';

  @override
  String get blockedUsers => 'Blocked people';

  @override
  String get noBlockedUsers => 'You haven\'t blocked anyone.';

  @override
  String get unblock => 'Unblock';

  @override
  String get blockedLabel => 'Blocked';

  @override
  String get signInIntro =>
      'Enter your phone number or email. No password: we text you a code or email you a sign-in link.';

  @override
  String get phoneOrEmail => 'Phone number or email';

  @override
  String get phoneOrEmailHint => '0532 123 45 67 or me@example.com';

  @override
  String get continueAction => 'Continue';

  @override
  String get newAccountNote =>
      'No account yet? One is created when you first sign in.';

  @override
  String codeSentTo(Object phone) {
    return 'We sent a 6-digit code to $phone.';
  }

  @override
  String get resendCode => 'Resend code';

  @override
  String get resendLink => 'Resend link';

  @override
  String resendIn(Object seconds) {
    return 'Resend (${seconds}s)';
  }

  @override
  String get changeNumber => 'Change number';

  @override
  String get changeEmail => 'Change email';

  @override
  String linkSentTo(Object email) {
    return 'We emailed a sign-in link to $email.';
  }

  @override
  String get linkInstructions =>
      'Open the email on this phone and tap the link: the app opens and signs you in. If it doesn\'t arrive within a few minutes, check your spam folder.';

  @override
  String get pasteLink => 'Use the link I copied';

  @override
  String get pasteLinkHelp =>
      'If the link opens in the browser instead of the app, copy it and tap this button.';

  @override
  String get linkEmailQuestion =>
      'Which email address was this sign-in link sent to?';

  @override
  String get demoFillCode => 'Demo: fill in the code';

  @override
  String get demoOpenLink => 'Demo: open the link from the email';

  @override
  String get errorInvalidIdentifier =>
      'Enter a valid phone number (0532 123 45 67) or email.';

  @override
  String get errorInvalidEmail => 'Invalid email address.';

  @override
  String get errorCodeExpired => 'The code has expired. Request a new one.';

  @override
  String get errorLinkInvalid =>
      'This link is invalid or has expired. Request a new one.';

  @override
  String get errorLinkEmailMismatch =>
      'This link was sent to a different email address.';

  @override
  String get errorPhoneUnavailable =>
      'Phone sign-in is unavailable right now. Try your email.';

  @override
  String get errorTooManyRequests =>
      'Too many attempts. Wait a bit and try again.';

  @override
  String get clipboardNoLink =>
      'No sign-in link on the clipboard. Copy the link from the email first.';

  @override
  String get searchPlaces => 'Search places';

  @override
  String get searchPlacesHint => 'Search places or addresses';

  @override
  String searchFrequentHint(String name) {
    return 'Most visited: $name';
  }

  @override
  String get frequentPlace => 'Your most visited';

  @override
  String get searchPlacesIntro =>
      'Find places nearby: type, or pick a kind above. Closest results come first.';

  @override
  String get noPlacesFound => 'No results. Try another word.';

  @override
  String get placeSearchFailed =>
      'Search failed. Check your internet connection.';

  @override
  String get placeSearchAttribution =>
      'Search: Photon · © OpenStreetMap contributors';

  @override
  String get directions => 'Directions';

  @override
  String get setMeetupHere => 'Set up a meetup here';

  @override
  String hoursOpenUntil(String time) {
    return 'Open · closes $time';
  }

  @override
  String hoursClosingSoon(String time) {
    return 'Closing soon · $time';
  }

  @override
  String hoursClosedUntil(String time) {
    return 'Closed · opens $time';
  }

  @override
  String get hoursAlwaysOpen => 'Open 24/7';

  @override
  String get hoursClosed => 'Closed';

  @override
  String showResultsOnMap(int count) {
    return 'Show all $count on the map';
  }

  @override
  String placesOnMapPill(int count) {
    return '$count places on the map · Clear';
  }

  @override
  String get chat => 'Chat';

  @override
  String chatUnread(int count) {
    return 'Chat · $count new';
  }

  @override
  String chatTitle(String title) {
    return '$title · Chat';
  }

  @override
  String get chatEmpty =>
      'No messages yet. Let everyone know if you\'re on your way or running late.';

  @override
  String get chatHint => 'Message';

  @override
  String get chatMessage => 'Message';

  @override
  String get chatMessageNew => 'Message · new';

  @override
  String get chatNewMessage => '💬 New message';

  @override
  String get chatQuickWhere => 'Where are you? 👀';

  @override
  String get chatDirectEmpty =>
      'No messages yet. Messages are deleted after 7 days.';

  @override
  String get chatDirectNotFriends =>
      'You\'re no longer friends, so you can\'t write here.';

  @override
  String chatLocationConfirmDirect(String name) {
    return 'Send your exact location to $name? It\'s deleted after 7 days.';
  }

  @override
  String get chatSend => 'Send';

  @override
  String get chatClosed => 'This meetup has ended, so the chat is closed.';

  @override
  String get chatDeclined =>
      'You declined this meetup, so you can\'t write here.';

  @override
  String get chatQuickOnMyWay => 'On my way 🚶';

  @override
  String get chatQuickLate => 'Running a bit late ⏰';

  @override
  String get chatQuickHere => 'I\'m here 📍';

  @override
  String get chatQuickOk => 'OK 👍';

  @override
  String get chatDelete => 'Delete message';

  @override
  String get chatDeleteConfirm => 'Delete this message for everyone?';

  @override
  String get chatReport => 'Report message';

  @override
  String get chatSendFailed => 'Couldn\'t send. Check your connection.';

  @override
  String get chatYou => 'You';

  @override
  String chatMessageLabel(String name, String time, String text) {
    return '$name, $time: $text';
  }

  @override
  String get openInGoogleMaps => 'Open in Google Maps';

  @override
  String get transitInGoogleMaps => 'Public transport';

  @override
  String get transitHelp =>
      'Metro, bus and ferry directions open in Google Maps.';

  @override
  String get routeSteps => 'Steps';

  @override
  String get noRouteSteps => 'No turn-by-turn steps for this route.';

  @override
  String get couldNotOpenMaps => 'Couldn\'t open Google Maps.';

  @override
  String get fastestRoute => 'Fastest';

  @override
  String get myStatus => 'Your status';

  @override
  String get statusQuestion => 'What are you up to?';

  @override
  String get statusHint =>
      'Friends who can see your location see it on your avatar and card. It clears itself when time is up.';

  @override
  String get statusAudience => 'Who sees it';

  @override
  String statusAudienceAll(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'All $count friends who see your location',
      one: 'The 1 friend who sees your location',
    );
    return '$_temp0';
  }

  @override
  String statusAudienceSome(int count, int total) {
    return '$count of the $total friends who see your location';
  }

  @override
  String get statusAudienceTitle => 'Who sees my status';

  @override
  String get statusAudienceDesc =>
      'Only friends who see your location can see your status. You can hide it from some of them here; they still see your location.';

  @override
  String get statusAudienceEveryone => 'Everyone';

  @override
  String get statusAudienceNoLocation =>
      'Doesn\'t see your location, so can\'t see your status either';

  @override
  String get statusCustomHint => 'Write your own…';

  @override
  String get statusFor => 'For how long?';

  @override
  String statusHours(int hours) {
    return '$hours h';
  }

  @override
  String get statusShare => 'Share';

  @override
  String get statusClear => 'Clear status';

  @override
  String statusUntil(String time) {
    return 'until $time';
  }

  @override
  String statusSaveFailed(String message) {
    return 'Couldn\'t save status: $message';
  }

  @override
  String get statusReading => 'Reading';

  @override
  String get statusStudying => 'Studying';

  @override
  String get statusEating => 'Eating';

  @override
  String get statusCoffee => 'Having coffee';

  @override
  String get statusWorking => 'Working';

  @override
  String get statusSport => 'Working out';

  @override
  String get statusAvailable => 'Free, come join!';

  @override
  String get statusAlone => 'Want some me-time';

  @override
  String get setStatus => 'Share status';

  @override
  String get recentSearches => 'Recent searches';

  @override
  String get clearRecent => 'Clear';

  @override
  String get placeCategoryCafe => 'Cafés';

  @override
  String get placeCategoryFood => 'Food';

  @override
  String get placeCategoryDessert => 'Dessert';

  @override
  String get placeCategoryBar => 'Bars';

  @override
  String get placeCategoryPark => 'Parks';

  @override
  String get placeCategoryCinema => 'Cinema';

  @override
  String get searchScopeNearMe => 'Near me';

  @override
  String get searchScopeMapArea => 'In map area';

  @override
  String get showWholeRoute => 'Show whole route';

  @override
  String compassDir(String dir) {
    String _temp0 = intl.Intl.selectLogic(dir, {
      'n': 'north',
      'ne': 'northeast',
      'e': 'east',
      'se': 'southeast',
      's': 'south',
      'sw': 'southwest',
      'w': 'west',
      'nw': 'northwest',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String distanceDirection(Object distance, Object direction) {
    return '$distance $direction';
  }

  @override
  String get inviteByLink => 'Invite link / QR code';

  @override
  String get inviteTitle => 'Your invite link';

  @override
  String get inviteExplain =>
      'Send the link, or let the person next to you scan the QR code with their phone camera. Whoever opens it sends you a friend request; once you accept, you see each other on the map. No email or phone number is shared.';

  @override
  String inviteValidUntil(String time) {
    return 'Valid until $time';
  }

  @override
  String get inviteCopy => 'Copy';

  @override
  String get inviteCopied => 'Link copied';

  @override
  String get inviteShare => 'Share';

  @override
  String inviteShareText(String link) {
    return 'Let\'s be friends on Arkada: $link';
  }

  @override
  String get inviteRenew => 'Create a new link';

  @override
  String get inviteRenewNote =>
      'The old link stops working. Use this if the link reached the wrong person.';

  @override
  String get inviteQrLabel => 'QR code of your invite link';

  @override
  String inviteFromTitle(String name) {
    return '$name is inviting you';
  }

  @override
  String inviteFromBody(String name) {
    return 'Send $name a friend request? Once they accept, you see each other on the map.';
  }

  @override
  String get inviteSendRequest => 'Send request';

  @override
  String get inviteInvalid =>
      'This invite link is invalid or has expired. Ask your friend for a new one.';

  @override
  String get inviteOwn => 'This is your own invite link. Send it to a friend.';

  @override
  String get inviteFailed => 'Could not send the request.';

  @override
  String get noFriendsPill => 'No friends yet · Invite someone';

  @override
  String get motionWalking => '🚶 walking';

  @override
  String get motionDriving => '🚗 driving';

  @override
  String get raceAllHere => '🎉 Everyone\'s here!';

  @override
  String atPlace(String place) {
    String _temp0 = intl.Intl.selectLogic(place, {
      'home': '🏠 at home',
      'work': '💼 at work',
      'school': '🎓 at school',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String placeName(String place) {
    String _temp0 = intl.Intl.selectLogic(place, {
      'home': 'Home',
      'work': 'Work',
      'school': 'School',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String get myPlaces => 'My places';

  @override
  String get myPlacesDesc =>
      'Home, work, school: friends see a label like \"🏠 at home\"';

  @override
  String get myPlacesInfo =>
      'Your places stay on this phone and are never sent to the server. When you are within 150 m of one, friends see 🏠 / 💼 / 🎓 on your avatar and a label like \"at home\" on your card; they never see the place itself. Friends who see only your area do not get this label either.';

  @override
  String get placeNotSet => 'Not set';

  @override
  String get placeSetHere => 'I\'m here';

  @override
  String placeSetHereHint(String place) {
    return 'Save your current location as $place';
  }

  @override
  String get placeRemove => 'Remove';

  @override
  String placeDistance(String distance) {
    return 'Saved · $distance away';
  }

  @override
  String get placeYouAreHere => 'Saved · you are here now';

  @override
  String placeSaved(String place) {
    return '$place saved';
  }

  @override
  String get placeNeedsLocation =>
      'Your location is not known yet. Is location permission on?';

  @override
  String nearestFriendPill(Object name, Object where) {
    return 'Nearest: $name, $where · Open list';
  }

  @override
  String get friendsListPill => 'Friends list, nearest first · Open';

  @override
  String get locationOffPill => 'Location permission is off · Turn on';

  @override
  String get locationServiceOffPill =>
      'Your phone\'s location is off · Turn on';

  @override
  String get offlinePill =>
      'Offline · changes will be sent when you\'re back online';

  @override
  String get noFriendsTitle => 'No friends yet';

  @override
  String get noFriendsBody =>
      'Send your invite link or let the person next to you scan your QR code. If you know their exact email or phone number, you can search for that too.';

  @override
  String get addByEmailOrPhone => 'Search by email or phone';

  @override
  String get settingsAction => 'Settings';

  @override
  String get replyComing => 'I\'m coming 👋';

  @override
  String replySent(String name) {
    return 'Sent ✓ $name will see it in the app.';
  }

  @override
  String get replyUndo => 'Undo';

  @override
  String get replyFailed =>
      'Couldn\'t send: their status may have changed or ended.';

  @override
  String comingOne(String name) {
    return '$name is coming';
  }

  @override
  String comingTwo(String a, String b) {
    return '$a and $b are coming';
  }

  @override
  String comingMany(String name, int count) {
    return '$name and $count more are coming';
  }

  @override
  String replyMeToo(String emoji) {
    return 'Me too $emoji';
  }

  @override
  String meTooOne(String name) {
    return '$name: me too!';
  }

  @override
  String meTooTwo(String a, String b) {
    return '$a and $b: me too!';
  }

  @override
  String meTooMany(String name, int count) {
    return '$name and $count more: me too!';
  }

  @override
  String get inviteLoadFailed =>
      'Couldn\'t create your invite link. Check your connection and try again.';

  @override
  String get raceMode => '🏁 Race mode';

  @override
  String get raceModeHint =>
      'Everyone\'s arrival time and place are shown. On the way, your distance and ETA are shared in the background too.';

  @override
  String get raceSafety => 'Drive safely: no speeding, follow traffic rules.';

  @override
  String raceArrivedCount(int arrived, int total) {
    return '$arrived of $total arrived';
  }

  @override
  String raceWinner(String name, String time) {
    return '🥇 $name arrived first · $time';
  }

  @override
  String raceWinnerYou(String time) {
    return '🥇 You arrived first · $time';
  }

  @override
  String arrivedAtTime(String time) {
    return 'Arrived $time';
  }

  @override
  String placeNth(int place) {
    return '#$place';
  }

  @override
  String raceArrivedSnack(String name, int place) {
    return '🏁 $name arrived — #$place';
  }

  @override
  String raceYouArrivedSnack(int place) {
    return '🏁 You arrived — #$place';
  }

  @override
  String get termsOfUse => 'Terms of use';

  @override
  String get openSourceLicenses => 'Open source licenses';

  @override
  String get exportData => 'Download my data';

  @override
  String get exportDataDesc =>
      'All your data on the server in one file (JSON): profile, friends, requests, meetups, last location and status.';

  @override
  String get exportPreparing => 'Preparing your data…';

  @override
  String get exportFailed =>
      'Couldn\'t get your data. Check your internet connection and try again.';

  @override
  String get readTerms => 'Read the terms of use';

  @override
  String get consentTerms => 'I have read and accept the terms of use.';

  @override
  String get updateRequiredTitle => 'Update required';

  @override
  String get updateRequiredBody =>
      'This version of Arkada is no longer supported. Your location sharing is paused until you update the app.';

  @override
  String get updateOpenStore => 'Update in the store';

  @override
  String viewerNewOne(String name) {
    return '$name can now see your location';
  }

  @override
  String viewerNewTwo(String a, String b) {
    return '$a and $b can now see your location';
  }

  @override
  String viewerNewMany(String name, int count) {
    return '$name and $count more can now see your location';
  }

  @override
  String viewerReminder(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count people can see your location',
      one: '1 person can see your location',
    );
    return '$_temp0 · review';
  }

  @override
  String get viewerDismiss => 'Dismiss';

  @override
  String viewerAddedOn(String date) {
    return 'added $date';
  }

  @override
  String get viewerNewBadge => 'New';

  @override
  String whoSeesMeCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count people',
      one: '1 person',
      zero: 'Nobody',
    );
    return '$_temp0';
  }

  @override
  String get consentCrash =>
      'If the app crashes, the error details and device model are sent to Google Firebase Crashlytics so we can fix it. Your location, name, email and phone are not included. You can turn this off in Settings.';

  @override
  String get crashReports => 'Crash reports';

  @override
  String get crashReportsDesc =>
      'If the app crashes, the error details and device information (model, system version) are sent to Google Firebase Crashlytics. Location, name, email and phone are not included.';

  @override
  String get appearance => 'Appearance';

  @override
  String get themeSystem => 'System';

  @override
  String get themeLight => 'Light';

  @override
  String get themeDark => 'Dark';

  @override
  String get appearanceDesc => 'App colors. The map has its own theme below.';

  @override
  String get accentColor => 'Accent color';

  @override
  String get accentColorDesc =>
      'Buttons, selections and the ring around your avatar on the map.';

  @override
  String get accentPink => 'Pink';

  @override
  String get accentLavender => 'Lavender';

  @override
  String get accentMint => 'Mint';

  @override
  String get accentPeach => 'Peach';

  @override
  String get accentSky => 'Sky';

  @override
  String get accentLemon => 'Lemon';

  @override
  String get introSkip => 'Skip';

  @override
  String get introNext => 'Next';

  @override
  String get introStart => 'Get started';

  @override
  String get intro1Title => 'Your friends on the map';

  @override
  String get intro1Body =>
      'See the friends you accept on a live map, right where they are.';

  @override
  String get intro2Title => 'You\'re in control';

  @override
  String get intro2Body =>
      'Hide from everyone with ghost mode, or from just one person in Settings.';

  @override
  String get intro3Title => 'Meet up';

  @override
  String get intro3Body =>
      'Long-press the map to pick a meeting point and invite friends.';

  @override
  String get intro4Title => 'Ready?';

  @override
  String get intro4Body =>
      'First a short consent, then location permission. You always choose what you share and with whom.';

  @override
  String introPage(int n, int total) {
    return 'Page $n of $total';
  }

  @override
  String get mapTheme => 'Map theme';

  @override
  String get mapThemePastel => 'Pastel';

  @override
  String get mapThemeNight => 'Night';

  @override
  String get mapThemePaper => 'Paper';

  @override
  String get mapThemeContrast => 'High contrast';

  @override
  String get mapThemeContrastSuggest =>
      'Your phone uses increased contrast. Use it on the map too?';

  @override
  String get mapThemeContrastUse => 'Use';

  @override
  String get autoNightMap => 'Automatic night map';

  @override
  String get autoNightMapDesc =>
      'Half an hour after sunset the map turns to Night, and back after sunrise. Times are worked out on your phone from your location.';

  @override
  String get mapThemeOcean => 'Ocean';

  @override
  String get mapThemeForest => 'Forest';

  @override
  String get mapThemeSunset => 'Sunset';

  @override
  String get mapThemeNeon => 'Neon';

  @override
  String get mapThemeAtlas => 'Retro atlas';

  @override
  String get mapThemeWinter => 'Winter';

  @override
  String get seasonalMap => 'Seasonal theme';

  @override
  String get seasonalMapDesc =>
      'In the winter months (December–February; June–August in the southern hemisphere) the daytime map turns to Winter.';

  @override
  String get snowfall => 'Snowfall';

  @override
  String get snowfallDesc =>
      'Light snow over the map when it\'s on Winter. Off when animations are turned off; uses a little more battery.';

  @override
  String get pokeTitle => 'Quick reaction';

  @override
  String get pokeWave => 'Wave';

  @override
  String get pokeHeart => 'Heart';

  @override
  String get pokeLaugh => 'Laugh';

  @override
  String get pokeFire => 'Fire';

  @override
  String get pokeHug => 'Hug';

  @override
  String pokeSend(String what) {
    return 'Send: $what';
  }

  @override
  String pokeSent(String emoji, String name) {
    return '$emoji sent ✓ $name will see it in the app.';
  }

  @override
  String get pokeWait => 'You just sent one. Wait a few seconds.';

  @override
  String get pokeFailed => 'Couldn\'t send. Check your connection.';

  @override
  String pokeFromOne(String emoji, String name) {
    return '$emoji $name sent you a reaction';
  }

  @override
  String pokeFromMany(String list) {
    return 'Reactions: $list';
  }

  @override
  String get historyTitle => 'Today';

  @override
  String get historyEntryDesc =>
      'Your route and stops, on this phone only, for 7 days';

  @override
  String get historyInfo =>
      'If you turn this on, your route and the places you stopped at are kept only on this phone. They are never sent to the server or shown to friends. Days older than 7 are deleted automatically.';

  @override
  String get historyKeep => 'Keep my daily route';

  @override
  String get historyKeepDesc => 'Only on this phone';

  @override
  String get historyPausedGhost => 'Paused while ghost mode is on';

  @override
  String get historyToday => 'Today';

  @override
  String get historyYesterday => 'Yesterday';

  @override
  String get historyEmpty =>
      'Nothing recorded for this day yet. Your route appears here as you move.';

  @override
  String historySummary(String distance, int stops) {
    String _temp0 = intl.Intl.pluralLogic(
      stops,
      locale: localeName,
      other: '$stops stops',
      one: '1 stop',
      zero: 'no stops',
    );
    return '$distance · $_temp0';
  }

  @override
  String get historyStop => 'Stop';

  @override
  String historyStopTime(String from, String to, String duration) {
    return '$from–$to · $duration';
  }

  @override
  String historyRouteLabel(String summary) {
    return 'Route drawing: $summary';
  }

  @override
  String get historyClear => 'Delete history';

  @override
  String get historyClearTitle => 'Delete your history?';

  @override
  String get historyClearBody =>
      'All routes kept on this phone will be deleted. This can\'t be undone.';

  @override
  String get historyOffTitle => 'Turn off daily route?';

  @override
  String get historyOffBody =>
      'Recording stops and the routes kept on this phone are deleted.';

  @override
  String get historyOff => 'Turn off';

  @override
  String get historyDeleted => 'History deleted';

  @override
  String batteryLevel(String charging, String level) {
    String _temp0 = intl.Intl.selectLogic(charging, {
      'yes': '⚡ $level% · charging',
      'other': '🔋 $level%',
    });
    return '$_temp0';
  }

  @override
  String get shareBattery => 'Share my battery level';

  @override
  String get shareBatteryDesc =>
      'Friends who see your exact location see it, rounded to 5%';

  @override
  String voiceInMeters(String meters, String instruction) {
    return 'In $meters meters, $instruction';
  }

  @override
  String voiceInKm(String km, String instruction) {
    return 'In $km kilometers, $instruction';
  }

  @override
  String get voiceArrived => 'You have arrived.';

  @override
  String get voiceRerouted => 'Rerouting.';

  @override
  String get navVoiceOn => 'Voice guidance: on';

  @override
  String get navVoiceOff => 'Voice guidance: off';

  @override
  String clusterTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count friends here',
      one: '1 friend here',
    );
    return '$_temp0';
  }

  @override
  String get clusterHint => 'Too close to tell apart on the map.';

  @override
  String get circles => 'Circles';

  @override
  String get circlesDesc =>
      'Family, school… Filter the map, share with a whole group';

  @override
  String get circlesInfo =>
      'Circles are only on this phone. Your friends don\'t see which circles they\'re in. Pick a circle in your friends list to see only those friends on the map.';

  @override
  String get circlesEmpty =>
      'No circles yet. Create one, for example “Family”.';

  @override
  String get circleNew => 'New circle';

  @override
  String get circleName => 'Name';

  @override
  String get circleNameHint => 'Family, School, Team…';

  @override
  String get circleIcon => 'Icon';

  @override
  String get circleLimit => 'You can have up to 10 circles.';

  @override
  String circleMembers(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count people',
      one: '1 person',
      zero: 'No one yet',
    );
    return '$_temp0';
  }

  @override
  String get circleWho => 'Who\'s in this circle?';

  @override
  String get circleShare => 'Share my location with this circle';

  @override
  String circleShareState(int on, int total) {
    return '$on of $total can see you';
  }

  @override
  String get circleShareGhost => 'Ghost mode is on: no one sees you right now.';

  @override
  String get circleRename => 'Edit name';

  @override
  String get circleDelete => 'Delete circle';

  @override
  String circleDeleteConfirm(String name) {
    return 'Delete “$name”? Your friends and sharing settings stay as they are.';
  }

  @override
  String get circleAll => 'Everyone';

  @override
  String get circleEdit => 'Edit circles';

  @override
  String circleOnMapPill(String name) {
    return 'Only $name on the map';
  }

  @override
  String get circleNoFriends =>
      'Add friends first; then you can put them in circles.';

  @override
  String get chatSendLocation => 'Send my location';

  @override
  String get chatLocationConfirm =>
      'Send your exact location to everyone in this meetup? It\'s deleted together with the meetup.';

  @override
  String get chatLocationSend => 'Send';

  @override
  String get chatLocationText => '📍 My location';

  @override
  String get chatLocationUnknown => 'Your location isn\'t known yet.';

  @override
  String get chatLocationGhost =>
      'Ghost mode is on: turn it off to send your location.';

  @override
  String get actionFailed =>
      'Couldn\'t do that. Check your connection and try again.';

  @override
  String get alertRequestTitle => 'Friend request';

  @override
  String alertRequestBody(String name) {
    return '$name wants to add you as a friend';
  }

  @override
  String get alertInviteTitle => 'Meetup invite';

  @override
  String alertInviteBody(String name, String title) {
    return '$name invited you: $title';
  }

  @override
  String get alertMessageBody => 'Sent you a message';

  @override
  String alertPokeBody(String emoji) {
    return 'Sent you $emoji';
  }

  @override
  String get alertComingBody => 'Is coming 👋';

  @override
  String get alertMeTooBody => 'Said \"me too\" to your status';

  @override
  String get settingsEventAlerts => 'Notifications';

  @override
  String get settingsEventAlertsSub =>
      'Requests, invites, messages and pokes while the app is in the background';

  @override
  String get offlineMapsTitle => 'Offline maps';

  @override
  String get offlineMapsEntryDesc => 'See the map without internet';

  @override
  String get offlineMapsIntro =>
      'Save the map of the area around you to your phone: it still shows when there\'s no internet (on the metro, abroad). Friends\' locations and directions still need internet.';

  @override
  String get offlineDownloadHere => 'Download the area around me';

  @override
  String offlineDownloadSize(int mb) {
    return 'About 20 × 20 km · ~$mb MB · Wi-Fi recommended';
  }

  @override
  String offlineDownloading(int percent) {
    return 'Downloading… $percent%';
  }

  @override
  String get offlineDownloadMap => 'Download the area shown on the map';

  @override
  String get offlineAreaMapName => 'Area chosen on the map';

  @override
  String get offlineAreaName => 'Around my location';

  @override
  String get offlineDone => 'Area downloaded: the map works offline here.';

  @override
  String get offlineNone => 'No areas downloaded yet.';

  @override
  String get offlineIncomplete => 'incomplete';

  @override
  String get offlineDeleteTitle => 'Delete this area?';

  @override
  String get offlineDeleteBody =>
      'The map of this area is removed from your phone. With internet the map shows as usual.';

  @override
  String get offlineDelete => 'Delete';

  @override
  String offlineAreaSize(String mb) {
    return '$mb MB';
  }

  @override
  String alertArrivedBody(String title) {
    return 'Arrived at the meetup: $title';
  }

  @override
  String get alertFriendTitle => 'New friend';

  @override
  String alertFriendBody(String name) {
    return '$name accepted your request';
  }

  @override
  String appVersion(String version) {
    return 'Version $version';
  }

  @override
  String get meetupWhen => 'When?';

  @override
  String get meetupWhenNow => 'Now';

  @override
  String get meetupWhenPick => 'Pick a time';

  @override
  String meetupStartsLabel(String when) {
    return 'Starts $when';
  }

  @override
  String whenToday(String time) {
    return 'today at $time';
  }

  @override
  String whenTomorrow(String time) {
    return 'tomorrow at $time';
  }

  @override
  String whenOn(String date, String time) {
    return '$date at $time';
  }

  @override
  String get meetupDurationFromStart => 'Counted from the start time.';

  @override
  String alertStartsSoonBody(String time) {
    return 'Starts at $time · time to head out';
  }

  @override
  String get whatsNewTitle => 'What\'s new';

  @override
  String get whatsNewOk => 'Great';

  @override
  String get whatsNewEntry => 'What\'s new';

  @override
  String get whatsNewEntryDesc => 'What came in recent versions';

  @override
  String get whatsNewScheduledTitle => 'Plan meetups ahead';

  @override
  String get whatsNewScheduledBody =>
      'Set a meetup for 7 pm; you get a reminder 15 minutes before it starts.';

  @override
  String get whatsNewShortcutsTitle => 'Icon shortcuts';

  @override
  String get whatsNewShortcutsBody =>
      'Long-press the Arkada icon: ghost mode, meetups, friends.';

  @override
  String get whatsNewOfflineTitle => 'Offline maps';

  @override
  String get whatsNewOfflineBody =>
      'Download where you are or where you\'re going; the map works without internet.';

  @override
  String get whatsNewAlertsTitle => 'Notifications';

  @override
  String get whatsNewAlertsBody =>
      'While the app is in the background, requests, invites, messages and pokes reach your phone.';

  @override
  String get whatsNewNavTitle => 'Live directions';

  @override
  String get whatsNewNavBody =>
      'Tap Start: the camera follows you and turns are spoken aloud.';

  @override
  String get meetupShare => 'Share';

  @override
  String meetupShareText(String title) {
    return 'Let\'s meet: $title';
  }
}
