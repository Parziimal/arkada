import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_tr.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'gen/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('tr'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'Arkada'**
  String get appTitle;

  /// No description provided for @email.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get email;

  /// No description provided for @smsCode.
  ///
  /// In en, this message translates to:
  /// **'SMS code'**
  String get smsCode;

  /// No description provided for @verify.
  ///
  /// In en, this message translates to:
  /// **'Verify'**
  String get verify;

  /// No description provided for @demoAccounts.
  ///
  /// In en, this message translates to:
  /// **'Demo accounts (tap to sign in)'**
  String get demoAccounts;

  /// No description provided for @errorInvalidCredentials.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t sign in to the demo account.'**
  String get errorInvalidCredentials;

  /// No description provided for @errorInvalidCode.
  ///
  /// In en, this message translates to:
  /// **'The code is wrong.'**
  String get errorInvalidCode;

  /// No description provided for @errorInvalidPhone.
  ///
  /// In en, this message translates to:
  /// **'Invalid phone number.'**
  String get errorInvalidPhone;

  /// No description provided for @errorUnknown.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong: {message}'**
  String errorUnknown(Object message);

  /// No description provided for @profileSetupTitle.
  ///
  /// In en, this message translates to:
  /// **'Create your profile'**
  String get profileSetupTitle;

  /// No description provided for @displayName.
  ///
  /// In en, this message translates to:
  /// **'Your name'**
  String get displayName;

  /// No description provided for @continueBtn.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get continueBtn;

  /// No description provided for @choosePhoto.
  ///
  /// In en, this message translates to:
  /// **'Choose photo'**
  String get choosePhoto;

  /// No description provided for @mapModeWalking.
  ///
  /// In en, this message translates to:
  /// **'Walking'**
  String get mapModeWalking;

  /// No description provided for @mapModeDriving.
  ///
  /// In en, this message translates to:
  /// **'Driving'**
  String get mapModeDriving;

  /// No description provided for @ghostMode.
  ///
  /// In en, this message translates to:
  /// **'Ghost mode'**
  String get ghostMode;

  /// No description provided for @ghostModeOn.
  ///
  /// In en, this message translates to:
  /// **'Ghost mode is on — nobody sees you'**
  String get ghostModeOn;

  /// No description provided for @ghostOffNow.
  ///
  /// In en, this message translates to:
  /// **'Ghost mode is off — friends can see you again'**
  String get ghostOffNow;

  /// No description provided for @ghostModeDesc.
  ///
  /// In en, this message translates to:
  /// **'When on, your location is never sent. Friends see nothing.'**
  String get ghostModeDesc;

  /// No description provided for @ghostTimed.
  ///
  /// In en, this message translates to:
  /// **'Timed ghost mode'**
  String get ghostTimed;

  /// No description provided for @ghostTimedDesc.
  ///
  /// In en, this message translates to:
  /// **'Hide for an hour or until morning; sharing turns back on by itself'**
  String get ghostTimedDesc;

  /// No description provided for @ghostUntil.
  ///
  /// In en, this message translates to:
  /// **'until {time}'**
  String ghostUntil(String time);

  /// No description provided for @ghostTimedTitle.
  ///
  /// In en, this message translates to:
  /// **'Hide for how long?'**
  String get ghostTimedTitle;

  /// No description provided for @ghostFor1h.
  ///
  /// In en, this message translates to:
  /// **'1 hour'**
  String get ghostFor1h;

  /// No description provided for @ghostFor3h.
  ///
  /// In en, this message translates to:
  /// **'3 hours'**
  String get ghostFor3h;

  /// No description provided for @ghostForMorning.
  ///
  /// In en, this message translates to:
  /// **'Until morning ({time})'**
  String ghostForMorning(String time);

  /// No description provided for @ghostForOff.
  ///
  /// In en, this message translates to:
  /// **'Until I turn it off'**
  String get ghostForOff;

  /// No description provided for @ghostTimedNote.
  ///
  /// In en, this message translates to:
  /// **'When the time is up, sharing turns back on: right away if Arkada is open, otherwise when you next open it.'**
  String get ghostTimedNote;

  /// No description provided for @friends.
  ///
  /// In en, this message translates to:
  /// **'Friends'**
  String get friends;

  /// No description provided for @meetups.
  ///
  /// In en, this message translates to:
  /// **'Meetups'**
  String get meetups;

  /// No description provided for @settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// No description provided for @goToFriend.
  ///
  /// In en, this message translates to:
  /// **'Go to them'**
  String get goToFriend;

  /// No description provided for @updatedAgo.
  ///
  /// In en, this message translates to:
  /// **'Updated {time}'**
  String updatedAgo(Object time);

  /// No description provided for @locationMocked.
  ///
  /// In en, this message translates to:
  /// **'⚠️ Location not verified: a mock location app may be on'**
  String get locationMocked;

  /// No description provided for @justNow.
  ///
  /// In en, this message translates to:
  /// **'just now'**
  String get justNow;

  /// No description provided for @minutesAgo.
  ///
  /// In en, this message translates to:
  /// **'{n} min ago'**
  String minutesAgo(Object n);

  /// No description provided for @hoursAgo.
  ///
  /// In en, this message translates to:
  /// **'{n} h ago'**
  String hoursAgo(Object n);

  /// No description provided for @distanceAway.
  ///
  /// In en, this message translates to:
  /// **'{distance} away'**
  String distanceAway(Object distance);

  /// No description provided for @locationHidden.
  ///
  /// In en, this message translates to:
  /// **'Location not shared with you'**
  String get locationHidden;

  /// No description provided for @incomingRequests.
  ///
  /// In en, this message translates to:
  /// **'Friend requests'**
  String get incomingRequests;

  /// No description provided for @outgoingRequests.
  ///
  /// In en, this message translates to:
  /// **'Sent requests'**
  String get outgoingRequests;

  /// No description provided for @accept.
  ///
  /// In en, this message translates to:
  /// **'Accept'**
  String get accept;

  /// No description provided for @decline.
  ///
  /// In en, this message translates to:
  /// **'Decline'**
  String get decline;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @addFriend.
  ///
  /// In en, this message translates to:
  /// **'Add friend'**
  String get addFriend;

  /// No description provided for @searchHint.
  ///
  /// In en, this message translates to:
  /// **'Email or phone number'**
  String get searchHint;

  /// No description provided for @search.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get search;

  /// No description provided for @sendRequest.
  ///
  /// In en, this message translates to:
  /// **'Send request'**
  String get sendRequest;

  /// No description provided for @requestSent.
  ///
  /// In en, this message translates to:
  /// **'Request sent. They must accept before anyone sees a location.'**
  String get requestSent;

  /// No description provided for @requestAccepted.
  ///
  /// In en, this message translates to:
  /// **'You are now friends!'**
  String get requestAccepted;

  /// No description provided for @alreadyFriends.
  ///
  /// In en, this message translates to:
  /// **'You are already friends.'**
  String get alreadyFriends;

  /// No description provided for @cannotAddSelf.
  ///
  /// In en, this message translates to:
  /// **'You can\'t add yourself.'**
  String get cannotAddSelf;

  /// No description provided for @noResults.
  ///
  /// In en, this message translates to:
  /// **'No user found.'**
  String get noResults;

  /// No description provided for @noFriends.
  ///
  /// In en, this message translates to:
  /// **'No friends yet. Add someone with their email or phone.'**
  String get noFriends;

  /// No description provided for @removeFriend.
  ///
  /// In en, this message translates to:
  /// **'Remove friend'**
  String get removeFriend;

  /// No description provided for @removeFriendConfirm.
  ///
  /// In en, this message translates to:
  /// **'Remove {name} from your friends? You will stop seeing each other.'**
  String removeFriendConfirm(Object name);

  /// No description provided for @whoSeesMe.
  ///
  /// In en, this message translates to:
  /// **'Who sees my location'**
  String get whoSeesMe;

  /// No description provided for @whoSeesMeDesc.
  ///
  /// In en, this message translates to:
  /// **'Turn off a friend to stop sharing your location with only them.'**
  String get whoSeesMeDesc;

  /// No description provided for @sharingOn.
  ///
  /// In en, this message translates to:
  /// **'Can see you'**
  String get sharingOn;

  /// No description provided for @sharingOff.
  ///
  /// In en, this message translates to:
  /// **'Hidden from them'**
  String get sharingOff;

  /// No description provided for @sharingApprox.
  ///
  /// In en, this message translates to:
  /// **'Sees only your area'**
  String get sharingApprox;

  /// No description provided for @approxToggle.
  ///
  /// In en, this message translates to:
  /// **'Area only (~1 km)'**
  String get approxToggle;

  /// No description provided for @approxToggleDesc.
  ///
  /// In en, this message translates to:
  /// **'Sees a roughly 1 km area instead of your exact spot.'**
  String get approxToggleDesc;

  /// No description provided for @approxShown.
  ///
  /// In en, this message translates to:
  /// **'📍 approximate, ~1 km'**
  String get approxShown;

  /// No description provided for @whoSeesMeGhost.
  ///
  /// In en, this message translates to:
  /// **'Ghost mode is on: currently nobody sees your location.'**
  String get whoSeesMeGhost;

  /// No description provided for @language.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// No description provided for @turkish.
  ///
  /// In en, this message translates to:
  /// **'Türkçe'**
  String get turkish;

  /// No description provided for @english.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get english;

  /// No description provided for @signOut.
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get signOut;

  /// No description provided for @profile.
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get profile;

  /// No description provided for @backgroundSharing.
  ///
  /// In en, this message translates to:
  /// **'Share in background'**
  String get backgroundSharing;

  /// No description provided for @backgroundSharingDesc.
  ///
  /// In en, this message translates to:
  /// **'Keep sharing while the app is in the background. A notification shows while sharing (Android).'**
  String get backgroundSharingDesc;

  /// No description provided for @batteryOptTitle.
  ///
  /// In en, this message translates to:
  /// **'Battery saver may stop sharing'**
  String get batteryOptTitle;

  /// No description provided for @batteryOptDesc.
  ///
  /// In en, this message translates to:
  /// **'Exempt Arkada from battery restrictions'**
  String get batteryOptDesc;

  /// No description provided for @batteryOptRestricted.
  ///
  /// In en, this message translates to:
  /// **'Your phone restricts Arkada in the background, so sharing stops when you leave the app.'**
  String get batteryOptRestricted;

  /// No description provided for @batteryGuideTitle.
  ///
  /// In en, this message translates to:
  /// **'Keep sharing in the background'**
  String get batteryGuideTitle;

  /// No description provided for @batteryGuideIntro.
  ///
  /// In en, this message translates to:
  /// **'To save battery, some phones close apps running in the background. So that friends keep seeing you:'**
  String get batteryGuideIntro;

  /// No description provided for @batteryGuideStep.
  ///
  /// In en, this message translates to:
  /// **'App info → Battery → Unrestricted (on some phones: \"Don\'t optimize\").'**
  String get batteryGuideStep;

  /// No description provided for @batteryGuideXiaomi.
  ///
  /// In en, this message translates to:
  /// **'Xiaomi, Redmi, POCO: Settings → Apps → Arkada → turn on Autostart; Battery saver → No restrictions.'**
  String get batteryGuideXiaomi;

  /// No description provided for @batteryGuideSamsung.
  ///
  /// In en, this message translates to:
  /// **'Samsung: Settings → Battery → Background usage limits → remove Arkada from Sleeping apps, or add it to Never sleeping apps.'**
  String get batteryGuideSamsung;

  /// No description provided for @batteryGuideHuawei.
  ///
  /// In en, this message translates to:
  /// **'Huawei, Honor: Settings → Battery → App launch → Arkada → Manage manually, and turn on all three options.'**
  String get batteryGuideHuawei;

  /// No description provided for @batteryGuideOppo.
  ///
  /// In en, this message translates to:
  /// **'OPPO, realme, OnePlus: Settings → Battery → Arkada → Allow background activity.'**
  String get batteryGuideOppo;

  /// No description provided for @batteryGuideVivo.
  ///
  /// In en, this message translates to:
  /// **'vivo: Settings → Battery → High background power consumption → turn on Arkada.'**
  String get batteryGuideVivo;

  /// No description provided for @batteryGuideSwipe.
  ///
  /// In en, this message translates to:
  /// **'Don\'t swipe Arkada away from recent apps: that stops sharing until you open it again.'**
  String get batteryGuideSwipe;

  /// No description provided for @batteryGuideMore.
  ///
  /// In en, this message translates to:
  /// **'Steps for other phones: dontkillmyapp.com'**
  String get batteryGuideMore;

  /// No description provided for @batteryGuideOpen.
  ///
  /// In en, this message translates to:
  /// **'Open settings'**
  String get batteryGuideOpen;

  /// No description provided for @permissionStatus.
  ///
  /// In en, this message translates to:
  /// **'Location permission: {status}'**
  String permissionStatus(Object status);

  /// No description provided for @permAlways.
  ///
  /// In en, this message translates to:
  /// **'Always'**
  String get permAlways;

  /// No description provided for @permWhileInUse.
  ///
  /// In en, this message translates to:
  /// **'While using the app'**
  String get permWhileInUse;

  /// No description provided for @permDenied.
  ///
  /// In en, this message translates to:
  /// **'Denied'**
  String get permDenied;

  /// No description provided for @permServiceOff.
  ///
  /// In en, this message translates to:
  /// **'Location services are off'**
  String get permServiceOff;

  /// No description provided for @openSettings.
  ///
  /// In en, this message translates to:
  /// **'Open settings'**
  String get openSettings;

  /// No description provided for @permTitle.
  ///
  /// In en, this message translates to:
  /// **'Share your location with friends'**
  String get permTitle;

  /// No description provided for @permBody.
  ///
  /// In en, this message translates to:
  /// **'Arkada shows your location on the map only to friends you have accepted. You can hide from everyone with ghost mode or from a single friend in settings at any time.'**
  String get permBody;

  /// No description provided for @permBackgroundTitle.
  ///
  /// In en, this message translates to:
  /// **'Share while the app is closed?'**
  String get permBackgroundTitle;

  /// No description provided for @permBackgroundBody.
  ///
  /// In en, this message translates to:
  /// **'So friends can find you when you are not looking at the app, allow location \"All the time\". Updates slow down when you are not moving to save battery. You can turn this off anytime. While sharing, a small notification stays in the status bar, so notification permission is requested too.'**
  String get permBackgroundBody;

  /// No description provided for @allow.
  ///
  /// In en, this message translates to:
  /// **'Allow'**
  String get allow;

  /// No description provided for @notNow.
  ///
  /// In en, this message translates to:
  /// **'Not now'**
  String get notNow;

  /// No description provided for @permNeeded.
  ///
  /// In en, this message translates to:
  /// **'Location permission is needed to see yourself on the map.'**
  String get permNeeded;

  /// No description provided for @notifTitle.
  ///
  /// In en, this message translates to:
  /// **'Arkada is sharing your location'**
  String get notifTitle;

  /// No description provided for @notifText.
  ///
  /// In en, this message translates to:
  /// **'Only your accepted friends can see it. Turn on ghost mode to stop.'**
  String get notifText;

  /// No description provided for @navTitle.
  ///
  /// In en, this message translates to:
  /// **'To {name}'**
  String navTitle(Object name);

  /// No description provided for @remaining.
  ///
  /// In en, this message translates to:
  /// **'Remaining'**
  String get remaining;

  /// No description provided for @eta.
  ///
  /// In en, this message translates to:
  /// **'ETA'**
  String get eta;

  /// No description provided for @arrived.
  ///
  /// In en, this message translates to:
  /// **'You\'ve arrived!'**
  String get arrived;

  /// No description provided for @approximateRoute.
  ///
  /// In en, this message translates to:
  /// **'Approximate straight line (add an OpenRouteService key for real roads)'**
  String get approximateRoute;

  /// No description provided for @recalculating.
  ///
  /// In en, this message translates to:
  /// **'Calculating route…'**
  String get recalculating;

  /// No description provided for @walking.
  ///
  /// In en, this message translates to:
  /// **'Walking'**
  String get walking;

  /// No description provided for @driving.
  ///
  /// In en, this message translates to:
  /// **'Driving'**
  String get driving;

  /// No description provided for @endNavigation.
  ///
  /// In en, this message translates to:
  /// **'End'**
  String get endNavigation;

  /// No description provided for @navStart.
  ///
  /// In en, this message translates to:
  /// **'Start'**
  String get navStart;

  /// No description provided for @navRecenter.
  ///
  /// In en, this message translates to:
  /// **'Re-centre'**
  String get navRecenter;

  /// No description provided for @navFollowRoute.
  ///
  /// In en, this message translates to:
  /// **'Follow the route'**
  String get navFollowRoute;

  /// No description provided for @approxSteps.
  ///
  /// In en, this message translates to:
  /// **'≈ {count} steps'**
  String approxSteps(String count);

  /// No description provided for @navWalkedSteps.
  ///
  /// In en, this message translates to:
  /// **'You\'ve walked ≈ {count} steps'**
  String navWalkedSteps(String count);

  /// No description provided for @waitingLocation.
  ///
  /// In en, this message translates to:
  /// **'Waiting for locations…'**
  String get waitingLocation;

  /// No description provided for @targetLocationUnknown.
  ///
  /// In en, this message translates to:
  /// **'Their location is not available right now.'**
  String get targetLocationUnknown;

  /// No description provided for @createMeetup.
  ///
  /// In en, this message translates to:
  /// **'Create meetup point'**
  String get createMeetup;

  /// No description provided for @meetupTitle.
  ///
  /// In en, this message translates to:
  /// **'Title'**
  String get meetupTitle;

  /// No description provided for @meetupTitleHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Coffee ☕'**
  String get meetupTitleHint;

  /// No description provided for @duration.
  ///
  /// In en, this message translates to:
  /// **'Ends after'**
  String get duration;

  /// No description provided for @hoursShort.
  ///
  /// In en, this message translates to:
  /// **'{n} h'**
  String hoursShort(Object n);

  /// No description provided for @inviteFriends.
  ///
  /// In en, this message translates to:
  /// **'Invite friends'**
  String get inviteFriends;

  /// No description provided for @create.
  ///
  /// In en, this message translates to:
  /// **'Create'**
  String get create;

  /// No description provided for @meetupCreated.
  ///
  /// In en, this message translates to:
  /// **'Meetup created, invitations sent.'**
  String get meetupCreated;

  /// No description provided for @invitedBy.
  ///
  /// In en, this message translates to:
  /// **'Invited by {name}'**
  String invitedBy(Object name);

  /// No description provided for @endMeetup.
  ///
  /// In en, this message translates to:
  /// **'End meetup'**
  String get endMeetup;

  /// No description provided for @endMeetupConfirm.
  ///
  /// In en, this message translates to:
  /// **'End this meetup? The pin disappears for everyone.'**
  String get endMeetupConfirm;

  /// No description provided for @participants.
  ///
  /// In en, this message translates to:
  /// **'Participants'**
  String get participants;

  /// No description provided for @statusInvited.
  ///
  /// In en, this message translates to:
  /// **'Invited'**
  String get statusInvited;

  /// No description provided for @statusAccepted.
  ///
  /// In en, this message translates to:
  /// **'Coming'**
  String get statusAccepted;

  /// No description provided for @statusDeclined.
  ///
  /// In en, this message translates to:
  /// **'Declined'**
  String get statusDeclined;

  /// No description provided for @getDirections.
  ///
  /// In en, this message translates to:
  /// **'Get directions'**
  String get getDirections;

  /// No description provided for @noMeetups.
  ///
  /// In en, this message translates to:
  /// **'No active meetups. Long-press the map to create one.'**
  String get noMeetups;

  /// No description provided for @expiresIn.
  ///
  /// In en, this message translates to:
  /// **'Ends in {time}'**
  String expiresIn(Object time);

  /// No description provided for @arrivedShort.
  ///
  /// In en, this message translates to:
  /// **'Arrived'**
  String get arrivedShort;

  /// No description provided for @noEta.
  ///
  /// In en, this message translates to:
  /// **'No info yet'**
  String get noEta;

  /// No description provided for @selectAtLeastOne.
  ///
  /// In en, this message translates to:
  /// **'Select at least one friend.'**
  String get selectAtLeastOne;

  /// No description provided for @you.
  ///
  /// In en, this message translates to:
  /// **'You'**
  String get you;

  /// No description provided for @demoBanner.
  ///
  /// In en, this message translates to:
  /// **'Demo: {mode}'**
  String demoBanner(Object mode);

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retry;

  /// No description provided for @close.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @ok.
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get ok;

  /// No description provided for @meetupPin.
  ///
  /// In en, this message translates to:
  /// **'Meetup: {title}'**
  String meetupPin(Object title);

  /// No description provided for @details.
  ///
  /// In en, this message translates to:
  /// **'Details'**
  String get details;

  /// No description provided for @myLocation.
  ///
  /// In en, this message translates to:
  /// **'My location'**
  String get myLocation;

  /// No description provided for @pendingInvites.
  ///
  /// In en, this message translates to:
  /// **'{n} invitation(s)'**
  String pendingInvites(Object n);

  /// No description provided for @lastUploaded.
  ///
  /// In en, this message translates to:
  /// **'Last shared {time}'**
  String lastUploaded(Object time);

  /// No description provided for @backgroundActive.
  ///
  /// In en, this message translates to:
  /// **'Background sharing active'**
  String get backgroundActive;

  /// No description provided for @about.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get about;

  /// No description provided for @mapAttribution.
  ///
  /// In en, this message translates to:
  /// **'Map: OpenFreeMap © OpenMapTiles, data © OpenStreetMap contributors. Building heights: GHSL © EU/JRC (CC BY 4.0). Place search: Photon (komoot)'**
  String get mapAttribution;

  /// No description provided for @deleteAccount.
  ///
  /// In en, this message translates to:
  /// **'Delete my account'**
  String get deleteAccount;

  /// No description provided for @deleteAccountDesc.
  ///
  /// In en, this message translates to:
  /// **'Permanently deletes your profile, location, friendships and meetups.'**
  String get deleteAccountDesc;

  /// No description provided for @deleteAccountConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete your account?'**
  String get deleteAccountConfirmTitle;

  /// No description provided for @deleteAccountConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'Your profile, last location, friendships (on both sides), friend requests and the meetups you created will be permanently deleted, and you will leave the meetups you were invited to. This cannot be undone.'**
  String get deleteAccountConfirmBody;

  /// No description provided for @deleteAccountConfirmBtn.
  ///
  /// In en, this message translates to:
  /// **'Delete permanently'**
  String get deleteAccountConfirmBtn;

  /// No description provided for @deletingAccount.
  ///
  /// In en, this message translates to:
  /// **'Deleting your account…'**
  String get deletingAccount;

  /// No description provided for @accountDeleted.
  ///
  /// In en, this message translates to:
  /// **'Your account has been deleted.'**
  String get accountDeleted;

  /// No description provided for @deleteAccountReauthTitle.
  ///
  /// In en, this message translates to:
  /// **'Confirm it\'s you first'**
  String get deleteAccountReauthTitle;

  /// No description provided for @deleteAccountReauthBody.
  ///
  /// In en, this message translates to:
  /// **'For your security, we need to confirm it\'s you before your account is deleted. You don\'t need to sign out.'**
  String get deleteAccountReauthBody;

  /// No description provided for @reauthTitle.
  ///
  /// In en, this message translates to:
  /// **'Confirm it\'s you'**
  String get reauthTitle;

  /// No description provided for @reauthIntroEmail.
  ///
  /// In en, this message translates to:
  /// **'We\'ll email a one-time link to {email}. Open it on this phone: you\'ll come back here and can continue deleting your account.'**
  String reauthIntroEmail(String email);

  /// No description provided for @reauthIntroPhone.
  ///
  /// In en, this message translates to:
  /// **'We\'ll text a one-time code to {phone}.'**
  String reauthIntroPhone(String phone);

  /// No description provided for @reauthSendLink.
  ///
  /// In en, this message translates to:
  /// **'Send link'**
  String get reauthSendLink;

  /// No description provided for @reauthSendCode.
  ///
  /// In en, this message translates to:
  /// **'Send code'**
  String get reauthSendCode;

  /// No description provided for @reauthNoTarget.
  ///
  /// In en, this message translates to:
  /// **'This account has no email address or phone number to confirm with. Sign out, sign back in and tap “Delete my account” again.'**
  String get reauthNoTarget;

  /// No description provided for @reauthLinkSent.
  ///
  /// In en, this message translates to:
  /// **'We emailed a confirmation link to {email}.'**
  String reauthLinkSent(String email);

  /// No description provided for @reauthLinkHelp.
  ///
  /// In en, this message translates to:
  /// **'Open the email on this phone and tap the link. You stay signed in; nothing is deleted until you confirm again.'**
  String get reauthLinkHelp;

  /// No description provided for @deleteAccountFailed.
  ///
  /// In en, this message translates to:
  /// **'Your account could not be deleted: {message}'**
  String deleteAccountFailed(Object message);

  /// No description provided for @emailNotVerified.
  ///
  /// In en, this message translates to:
  /// **'Email not verified: friends can\'t find you by email yet.'**
  String get emailNotVerified;

  /// No description provided for @sendVerification.
  ///
  /// In en, this message translates to:
  /// **'Send link'**
  String get sendVerification;

  /// No description provided for @verificationSent.
  ///
  /// In en, this message translates to:
  /// **'Verification email sent to {email}.'**
  String verificationSent(Object email);

  /// No description provided for @iVerified.
  ///
  /// In en, this message translates to:
  /// **'I verified'**
  String get iVerified;

  /// No description provided for @emailVerifiedNow.
  ///
  /// In en, this message translates to:
  /// **'Email verified. Friends can now find you.'**
  String get emailVerifiedNow;

  /// No description provided for @stillNotVerified.
  ///
  /// In en, this message translates to:
  /// **'Not verified yet. Tap the link in the email first.'**
  String get stillNotVerified;

  /// No description provided for @searchPrivacyNote.
  ///
  /// In en, this message translates to:
  /// **'Only people who know your exact email or phone number can find you.'**
  String get searchPrivacyNote;

  /// No description provided for @noConnection.
  ///
  /// In en, this message translates to:
  /// **'no internet connection'**
  String get noConnection;

  /// No description provided for @consentTitle.
  ///
  /// In en, this message translates to:
  /// **'Before you start'**
  String get consentTitle;

  /// No description provided for @consentIntro.
  ///
  /// In en, this message translates to:
  /// **'Arkada shares your location only with friends you choose. In short:'**
  String get consentIntro;

  /// No description provided for @consentLocation.
  ///
  /// In en, this message translates to:
  /// **'While sharing is on, your friends see your latest location. No location history is kept.'**
  String get consentLocation;

  /// No description provided for @consentWho.
  ///
  /// In en, this message translates to:
  /// **'Only friends you accept can see it. Hide any time with ghost mode.'**
  String get consentWho;

  /// No description provided for @consentAbroad.
  ///
  /// In en, this message translates to:
  /// **'Your data is stored on Google Firebase servers outside Turkey. For directions, the start and end points are sent to OpenRouteService; for place search, the search text and an approximate area are sent to Photon (komoot).'**
  String get consentAbroad;

  /// No description provided for @consentDelete.
  ///
  /// In en, this message translates to:
  /// **'Settings → Delete my account erases all your data.'**
  String get consentDelete;

  /// No description provided for @consentAge.
  ///
  /// In en, this message translates to:
  /// **'I am 13 or older.'**
  String get consentAge;

  /// No description provided for @consentAccept.
  ///
  /// In en, this message translates to:
  /// **'I explicitly consent to my location and profile being processed as described above and transferred to servers abroad.'**
  String get consentAccept;

  /// No description provided for @consentContinue.
  ///
  /// In en, this message translates to:
  /// **'I agree'**
  String get consentContinue;

  /// No description provided for @consentDecline.
  ///
  /// In en, this message translates to:
  /// **'I don\'t agree, sign out'**
  String get consentDecline;

  /// No description provided for @privacyPolicy.
  ///
  /// In en, this message translates to:
  /// **'Privacy policy'**
  String get privacyPolicy;

  /// No description provided for @readPrivacyPolicy.
  ///
  /// In en, this message translates to:
  /// **'Read the full privacy policy'**
  String get readPrivacyPolicy;

  /// No description provided for @privacyContactFallback.
  ///
  /// In en, this message translates to:
  /// **'the developer contact address on the app\'s store page'**
  String get privacyContactFallback;

  /// No description provided for @block.
  ///
  /// In en, this message translates to:
  /// **'Block'**
  String get block;

  /// No description provided for @blockConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Block {name}?'**
  String blockConfirmTitle(Object name);

  /// No description provided for @blockConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'Your friendship and any requests between you are removed. They can\'t send you requests or see your location, and their meetup invites are hidden. You can undo this in Settings → Blocked people.'**
  String get blockConfirmBody;

  /// No description provided for @blocked.
  ///
  /// In en, this message translates to:
  /// **'{name} blocked.'**
  String blocked(Object name);

  /// No description provided for @report.
  ///
  /// In en, this message translates to:
  /// **'Report'**
  String get report;

  /// No description provided for @reportTitle.
  ///
  /// In en, this message translates to:
  /// **'Report {name}'**
  String reportTitle(Object name);

  /// No description provided for @reportReasonSpam.
  ///
  /// In en, this message translates to:
  /// **'Spam or fake account'**
  String get reportReasonSpam;

  /// No description provided for @reportReasonInappropriate.
  ///
  /// In en, this message translates to:
  /// **'Inappropriate name or photo'**
  String get reportReasonInappropriate;

  /// No description provided for @reportReasonHarassment.
  ///
  /// In en, this message translates to:
  /// **'Harassment or bothering me'**
  String get reportReasonHarassment;

  /// No description provided for @reportReasonOther.
  ///
  /// In en, this message translates to:
  /// **'Something else'**
  String get reportReasonOther;

  /// No description provided for @reportNote.
  ///
  /// In en, this message translates to:
  /// **'Details (optional)'**
  String get reportNote;

  /// No description provided for @reportAlsoBlock.
  ///
  /// In en, this message translates to:
  /// **'Also block this person'**
  String get reportAlsoBlock;

  /// No description provided for @reportSend.
  ///
  /// In en, this message translates to:
  /// **'Send'**
  String get reportSend;

  /// No description provided for @reportSent.
  ///
  /// In en, this message translates to:
  /// **'Thanks, your report was sent. We\'ll review it.'**
  String get reportSent;

  /// No description provided for @blockedUsers.
  ///
  /// In en, this message translates to:
  /// **'Blocked people'**
  String get blockedUsers;

  /// No description provided for @noBlockedUsers.
  ///
  /// In en, this message translates to:
  /// **'You haven\'t blocked anyone.'**
  String get noBlockedUsers;

  /// No description provided for @unblock.
  ///
  /// In en, this message translates to:
  /// **'Unblock'**
  String get unblock;

  /// No description provided for @blockedLabel.
  ///
  /// In en, this message translates to:
  /// **'Blocked'**
  String get blockedLabel;

  /// No description provided for @signInIntro.
  ///
  /// In en, this message translates to:
  /// **'Enter your phone number or email. No password: we text you a code or email you a sign-in link.'**
  String get signInIntro;

  /// No description provided for @phoneOrEmail.
  ///
  /// In en, this message translates to:
  /// **'Phone number or email'**
  String get phoneOrEmail;

  /// No description provided for @phoneOrEmailHint.
  ///
  /// In en, this message translates to:
  /// **'0532 123 45 67 or me@example.com'**
  String get phoneOrEmailHint;

  /// No description provided for @continueAction.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get continueAction;

  /// No description provided for @newAccountNote.
  ///
  /// In en, this message translates to:
  /// **'No account yet? One is created when you first sign in.'**
  String get newAccountNote;

  /// No description provided for @codeSentTo.
  ///
  /// In en, this message translates to:
  /// **'We sent a 6-digit code to {phone}.'**
  String codeSentTo(Object phone);

  /// No description provided for @resendCode.
  ///
  /// In en, this message translates to:
  /// **'Resend code'**
  String get resendCode;

  /// No description provided for @resendLink.
  ///
  /// In en, this message translates to:
  /// **'Resend link'**
  String get resendLink;

  /// No description provided for @resendIn.
  ///
  /// In en, this message translates to:
  /// **'Resend ({seconds}s)'**
  String resendIn(Object seconds);

  /// No description provided for @changeNumber.
  ///
  /// In en, this message translates to:
  /// **'Change number'**
  String get changeNumber;

  /// No description provided for @changeEmail.
  ///
  /// In en, this message translates to:
  /// **'Change email'**
  String get changeEmail;

  /// No description provided for @linkSentTo.
  ///
  /// In en, this message translates to:
  /// **'We emailed a sign-in link to {email}.'**
  String linkSentTo(Object email);

  /// No description provided for @linkInstructions.
  ///
  /// In en, this message translates to:
  /// **'Open the email on this phone and tap the link: the app opens and signs you in. If it doesn\'t arrive within a few minutes, check your spam folder.'**
  String get linkInstructions;

  /// No description provided for @pasteLink.
  ///
  /// In en, this message translates to:
  /// **'Use the link I copied'**
  String get pasteLink;

  /// No description provided for @pasteLinkHelp.
  ///
  /// In en, this message translates to:
  /// **'If the link opens in the browser instead of the app, copy it and tap this button.'**
  String get pasteLinkHelp;

  /// No description provided for @linkEmailQuestion.
  ///
  /// In en, this message translates to:
  /// **'Which email address was this sign-in link sent to?'**
  String get linkEmailQuestion;

  /// No description provided for @demoFillCode.
  ///
  /// In en, this message translates to:
  /// **'Demo: fill in the code'**
  String get demoFillCode;

  /// No description provided for @demoOpenLink.
  ///
  /// In en, this message translates to:
  /// **'Demo: open the link from the email'**
  String get demoOpenLink;

  /// No description provided for @errorInvalidIdentifier.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid phone number (0532 123 45 67) or email.'**
  String get errorInvalidIdentifier;

  /// No description provided for @errorInvalidEmail.
  ///
  /// In en, this message translates to:
  /// **'Invalid email address.'**
  String get errorInvalidEmail;

  /// No description provided for @errorCodeExpired.
  ///
  /// In en, this message translates to:
  /// **'The code has expired. Request a new one.'**
  String get errorCodeExpired;

  /// No description provided for @errorLinkInvalid.
  ///
  /// In en, this message translates to:
  /// **'This link is invalid or has expired. Request a new one.'**
  String get errorLinkInvalid;

  /// No description provided for @errorLinkEmailMismatch.
  ///
  /// In en, this message translates to:
  /// **'This link was sent to a different email address.'**
  String get errorLinkEmailMismatch;

  /// No description provided for @errorPhoneUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Phone sign-in is unavailable right now. Try your email.'**
  String get errorPhoneUnavailable;

  /// No description provided for @errorTooManyRequests.
  ///
  /// In en, this message translates to:
  /// **'Too many attempts. Wait a bit and try again.'**
  String get errorTooManyRequests;

  /// No description provided for @clipboardNoLink.
  ///
  /// In en, this message translates to:
  /// **'No sign-in link on the clipboard. Copy the link from the email first.'**
  String get clipboardNoLink;

  /// No description provided for @searchPlaces.
  ///
  /// In en, this message translates to:
  /// **'Search places'**
  String get searchPlaces;

  /// No description provided for @searchPlacesHint.
  ///
  /// In en, this message translates to:
  /// **'Search places or addresses'**
  String get searchPlacesHint;

  /// No description provided for @searchFrequentHint.
  ///
  /// In en, this message translates to:
  /// **'Most visited: {name}'**
  String searchFrequentHint(String name);

  /// No description provided for @frequentPlace.
  ///
  /// In en, this message translates to:
  /// **'Your most visited'**
  String get frequentPlace;

  /// No description provided for @searchPlacesIntro.
  ///
  /// In en, this message translates to:
  /// **'Find places nearby: type, or pick a kind above. Closest results come first.'**
  String get searchPlacesIntro;

  /// No description provided for @noPlacesFound.
  ///
  /// In en, this message translates to:
  /// **'No results. Try another word.'**
  String get noPlacesFound;

  /// No description provided for @placeSearchFailed.
  ///
  /// In en, this message translates to:
  /// **'Search failed. Check your internet connection.'**
  String get placeSearchFailed;

  /// No description provided for @placeSearchAttribution.
  ///
  /// In en, this message translates to:
  /// **'Search: Photon · © OpenStreetMap contributors'**
  String get placeSearchAttribution;

  /// No description provided for @directions.
  ///
  /// In en, this message translates to:
  /// **'Directions'**
  String get directions;

  /// No description provided for @setMeetupHere.
  ///
  /// In en, this message translates to:
  /// **'Set up a meetup here'**
  String get setMeetupHere;

  /// No description provided for @hoursOpenUntil.
  ///
  /// In en, this message translates to:
  /// **'Open · closes {time}'**
  String hoursOpenUntil(String time);

  /// No description provided for @hoursClosingSoon.
  ///
  /// In en, this message translates to:
  /// **'Closing soon · {time}'**
  String hoursClosingSoon(String time);

  /// No description provided for @hoursClosedUntil.
  ///
  /// In en, this message translates to:
  /// **'Closed · opens {time}'**
  String hoursClosedUntil(String time);

  /// No description provided for @hoursAlwaysOpen.
  ///
  /// In en, this message translates to:
  /// **'Open 24/7'**
  String get hoursAlwaysOpen;

  /// No description provided for @hoursClosed.
  ///
  /// In en, this message translates to:
  /// **'Closed'**
  String get hoursClosed;

  /// No description provided for @showResultsOnMap.
  ///
  /// In en, this message translates to:
  /// **'Show all {count} on the map'**
  String showResultsOnMap(int count);

  /// No description provided for @placesOnMapPill.
  ///
  /// In en, this message translates to:
  /// **'{count} places on the map · Clear'**
  String placesOnMapPill(int count);

  /// No description provided for @chat.
  ///
  /// In en, this message translates to:
  /// **'Chat'**
  String get chat;

  /// No description provided for @chatUnread.
  ///
  /// In en, this message translates to:
  /// **'Chat · {count} new'**
  String chatUnread(int count);

  /// No description provided for @chatTitle.
  ///
  /// In en, this message translates to:
  /// **'{title} · Chat'**
  String chatTitle(String title);

  /// No description provided for @chatEmpty.
  ///
  /// In en, this message translates to:
  /// **'No messages yet. Let everyone know if you\'re on your way or running late.'**
  String get chatEmpty;

  /// No description provided for @chatHint.
  ///
  /// In en, this message translates to:
  /// **'Message'**
  String get chatHint;

  /// No description provided for @chatMessage.
  ///
  /// In en, this message translates to:
  /// **'Message'**
  String get chatMessage;

  /// No description provided for @chatMessageNew.
  ///
  /// In en, this message translates to:
  /// **'Message · new'**
  String get chatMessageNew;

  /// No description provided for @chatNewMessage.
  ///
  /// In en, this message translates to:
  /// **'💬 New message'**
  String get chatNewMessage;

  /// No description provided for @chatQuickWhere.
  ///
  /// In en, this message translates to:
  /// **'Where are you? 👀'**
  String get chatQuickWhere;

  /// No description provided for @chatDirectEmpty.
  ///
  /// In en, this message translates to:
  /// **'No messages yet. Messages are deleted after 7 days.'**
  String get chatDirectEmpty;

  /// No description provided for @chatDirectNotFriends.
  ///
  /// In en, this message translates to:
  /// **'You\'re no longer friends, so you can\'t write here.'**
  String get chatDirectNotFriends;

  /// No description provided for @chatLocationConfirmDirect.
  ///
  /// In en, this message translates to:
  /// **'Send your exact location to {name}? It\'s deleted after 7 days.'**
  String chatLocationConfirmDirect(String name);

  /// No description provided for @chatSend.
  ///
  /// In en, this message translates to:
  /// **'Send'**
  String get chatSend;

  /// No description provided for @chatClosed.
  ///
  /// In en, this message translates to:
  /// **'This meetup has ended, so the chat is closed.'**
  String get chatClosed;

  /// No description provided for @chatDeclined.
  ///
  /// In en, this message translates to:
  /// **'You declined this meetup, so you can\'t write here.'**
  String get chatDeclined;

  /// No description provided for @chatQuickOnMyWay.
  ///
  /// In en, this message translates to:
  /// **'On my way 🚶'**
  String get chatQuickOnMyWay;

  /// No description provided for @chatQuickLate.
  ///
  /// In en, this message translates to:
  /// **'Running a bit late ⏰'**
  String get chatQuickLate;

  /// No description provided for @chatQuickHere.
  ///
  /// In en, this message translates to:
  /// **'I\'m here 📍'**
  String get chatQuickHere;

  /// No description provided for @chatQuickOk.
  ///
  /// In en, this message translates to:
  /// **'OK 👍'**
  String get chatQuickOk;

  /// No description provided for @chatDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete message'**
  String get chatDelete;

  /// No description provided for @chatDeleteConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete this message for everyone?'**
  String get chatDeleteConfirm;

  /// No description provided for @chatReport.
  ///
  /// In en, this message translates to:
  /// **'Report message'**
  String get chatReport;

  /// No description provided for @chatSendFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t send. Check your connection.'**
  String get chatSendFailed;

  /// No description provided for @chatYou.
  ///
  /// In en, this message translates to:
  /// **'You'**
  String get chatYou;

  /// No description provided for @chatMessageLabel.
  ///
  /// In en, this message translates to:
  /// **'{name}, {time}: {text}'**
  String chatMessageLabel(String name, String time, String text);

  /// No description provided for @openInGoogleMaps.
  ///
  /// In en, this message translates to:
  /// **'Open in Google Maps'**
  String get openInGoogleMaps;

  /// No description provided for @transitInGoogleMaps.
  ///
  /// In en, this message translates to:
  /// **'Public transport'**
  String get transitInGoogleMaps;

  /// No description provided for @transitHelp.
  ///
  /// In en, this message translates to:
  /// **'Metro, bus and ferry directions open in Google Maps.'**
  String get transitHelp;

  /// No description provided for @routeSteps.
  ///
  /// In en, this message translates to:
  /// **'Steps'**
  String get routeSteps;

  /// No description provided for @noRouteSteps.
  ///
  /// In en, this message translates to:
  /// **'No turn-by-turn steps for this route.'**
  String get noRouteSteps;

  /// No description provided for @couldNotOpenMaps.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t open Google Maps.'**
  String get couldNotOpenMaps;

  /// No description provided for @fastestRoute.
  ///
  /// In en, this message translates to:
  /// **'Fastest'**
  String get fastestRoute;

  /// No description provided for @myStatus.
  ///
  /// In en, this message translates to:
  /// **'Your status'**
  String get myStatus;

  /// No description provided for @statusQuestion.
  ///
  /// In en, this message translates to:
  /// **'What are you up to?'**
  String get statusQuestion;

  /// No description provided for @statusHint.
  ///
  /// In en, this message translates to:
  /// **'Friends who can see your location see it on your avatar and card. It clears itself when time is up.'**
  String get statusHint;

  /// No description provided for @statusAudience.
  ///
  /// In en, this message translates to:
  /// **'Who sees it'**
  String get statusAudience;

  /// No description provided for @statusAudienceAll.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{The 1 friend who sees your location} other{All {count} friends who see your location}}'**
  String statusAudienceAll(int count);

  /// No description provided for @statusAudienceSome.
  ///
  /// In en, this message translates to:
  /// **'{count} of the {total} friends who see your location'**
  String statusAudienceSome(int count, int total);

  /// No description provided for @statusAudienceTitle.
  ///
  /// In en, this message translates to:
  /// **'Who sees my status'**
  String get statusAudienceTitle;

  /// No description provided for @statusAudienceDesc.
  ///
  /// In en, this message translates to:
  /// **'Only friends who see your location can see your status. You can hide it from some of them here; they still see your location.'**
  String get statusAudienceDesc;

  /// No description provided for @statusAudienceEveryone.
  ///
  /// In en, this message translates to:
  /// **'Everyone'**
  String get statusAudienceEveryone;

  /// No description provided for @statusAudienceNoLocation.
  ///
  /// In en, this message translates to:
  /// **'Doesn\'t see your location, so can\'t see your status either'**
  String get statusAudienceNoLocation;

  /// No description provided for @statusCustomHint.
  ///
  /// In en, this message translates to:
  /// **'Write your own…'**
  String get statusCustomHint;

  /// No description provided for @statusFor.
  ///
  /// In en, this message translates to:
  /// **'For how long?'**
  String get statusFor;

  /// No description provided for @statusHours.
  ///
  /// In en, this message translates to:
  /// **'{hours} h'**
  String statusHours(int hours);

  /// No description provided for @statusShare.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get statusShare;

  /// No description provided for @statusClear.
  ///
  /// In en, this message translates to:
  /// **'Clear status'**
  String get statusClear;

  /// No description provided for @statusUntil.
  ///
  /// In en, this message translates to:
  /// **'until {time}'**
  String statusUntil(String time);

  /// No description provided for @statusSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t save status: {message}'**
  String statusSaveFailed(String message);

  /// No description provided for @statusReading.
  ///
  /// In en, this message translates to:
  /// **'Reading'**
  String get statusReading;

  /// No description provided for @statusStudying.
  ///
  /// In en, this message translates to:
  /// **'Studying'**
  String get statusStudying;

  /// No description provided for @statusEating.
  ///
  /// In en, this message translates to:
  /// **'Eating'**
  String get statusEating;

  /// No description provided for @statusCoffee.
  ///
  /// In en, this message translates to:
  /// **'Having coffee'**
  String get statusCoffee;

  /// No description provided for @statusWorking.
  ///
  /// In en, this message translates to:
  /// **'Working'**
  String get statusWorking;

  /// No description provided for @statusSport.
  ///
  /// In en, this message translates to:
  /// **'Working out'**
  String get statusSport;

  /// No description provided for @statusAvailable.
  ///
  /// In en, this message translates to:
  /// **'Free, come join!'**
  String get statusAvailable;

  /// No description provided for @statusAlone.
  ///
  /// In en, this message translates to:
  /// **'Want some me-time'**
  String get statusAlone;

  /// No description provided for @setStatus.
  ///
  /// In en, this message translates to:
  /// **'Share status'**
  String get setStatus;

  /// No description provided for @recentSearches.
  ///
  /// In en, this message translates to:
  /// **'Recent searches'**
  String get recentSearches;

  /// No description provided for @clearRecent.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get clearRecent;

  /// No description provided for @placeCategoryCafe.
  ///
  /// In en, this message translates to:
  /// **'Cafés'**
  String get placeCategoryCafe;

  /// No description provided for @placeCategoryFood.
  ///
  /// In en, this message translates to:
  /// **'Food'**
  String get placeCategoryFood;

  /// No description provided for @placeCategoryDessert.
  ///
  /// In en, this message translates to:
  /// **'Dessert'**
  String get placeCategoryDessert;

  /// No description provided for @placeCategoryBar.
  ///
  /// In en, this message translates to:
  /// **'Bars'**
  String get placeCategoryBar;

  /// No description provided for @placeCategoryPark.
  ///
  /// In en, this message translates to:
  /// **'Parks'**
  String get placeCategoryPark;

  /// No description provided for @placeCategoryCinema.
  ///
  /// In en, this message translates to:
  /// **'Cinema'**
  String get placeCategoryCinema;

  /// No description provided for @searchScopeNearMe.
  ///
  /// In en, this message translates to:
  /// **'Near me'**
  String get searchScopeNearMe;

  /// No description provided for @searchScopeMapArea.
  ///
  /// In en, this message translates to:
  /// **'In map area'**
  String get searchScopeMapArea;

  /// No description provided for @showWholeRoute.
  ///
  /// In en, this message translates to:
  /// **'Show whole route'**
  String get showWholeRoute;

  /// No description provided for @compassDir.
  ///
  /// In en, this message translates to:
  /// **'{dir, select, n{north} ne{northeast} e{east} se{southeast} s{south} sw{southwest} w{west} nw{northwest} other{}}'**
  String compassDir(String dir);

  /// No description provided for @distanceDirection.
  ///
  /// In en, this message translates to:
  /// **'{distance} {direction}'**
  String distanceDirection(Object distance, Object direction);

  /// No description provided for @inviteByLink.
  ///
  /// In en, this message translates to:
  /// **'Invite link / QR code'**
  String get inviteByLink;

  /// No description provided for @inviteTitle.
  ///
  /// In en, this message translates to:
  /// **'Your invite link'**
  String get inviteTitle;

  /// No description provided for @inviteExplain.
  ///
  /// In en, this message translates to:
  /// **'Send the link, or let the person next to you scan the QR code with their phone camera. Whoever opens it sends you a friend request; once you accept, you see each other on the map. No email or phone number is shared.'**
  String get inviteExplain;

  /// No description provided for @inviteValidUntil.
  ///
  /// In en, this message translates to:
  /// **'Valid until {time}'**
  String inviteValidUntil(String time);

  /// No description provided for @inviteCopy.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get inviteCopy;

  /// No description provided for @inviteCopied.
  ///
  /// In en, this message translates to:
  /// **'Link copied'**
  String get inviteCopied;

  /// No description provided for @inviteShare.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get inviteShare;

  /// No description provided for @inviteShareText.
  ///
  /// In en, this message translates to:
  /// **'Let\'s be friends on Arkada: {link}'**
  String inviteShareText(String link);

  /// No description provided for @inviteRenew.
  ///
  /// In en, this message translates to:
  /// **'Create a new link'**
  String get inviteRenew;

  /// No description provided for @inviteRenewNote.
  ///
  /// In en, this message translates to:
  /// **'The old link stops working. Use this if the link reached the wrong person.'**
  String get inviteRenewNote;

  /// No description provided for @inviteQrLabel.
  ///
  /// In en, this message translates to:
  /// **'QR code of your invite link'**
  String get inviteQrLabel;

  /// No description provided for @inviteFromTitle.
  ///
  /// In en, this message translates to:
  /// **'{name} is inviting you'**
  String inviteFromTitle(String name);

  /// No description provided for @inviteFromBody.
  ///
  /// In en, this message translates to:
  /// **'Send {name} a friend request? Once they accept, you see each other on the map.'**
  String inviteFromBody(String name);

  /// No description provided for @inviteSendRequest.
  ///
  /// In en, this message translates to:
  /// **'Send request'**
  String get inviteSendRequest;

  /// No description provided for @inviteInvalid.
  ///
  /// In en, this message translates to:
  /// **'This invite link is invalid or has expired. Ask your friend for a new one.'**
  String get inviteInvalid;

  /// No description provided for @inviteOwn.
  ///
  /// In en, this message translates to:
  /// **'This is your own invite link. Send it to a friend.'**
  String get inviteOwn;

  /// No description provided for @inviteFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not send the request.'**
  String get inviteFailed;

  /// No description provided for @noFriendsPill.
  ///
  /// In en, this message translates to:
  /// **'No friends yet · Invite someone'**
  String get noFriendsPill;

  /// No description provided for @motionWalking.
  ///
  /// In en, this message translates to:
  /// **'🚶 walking'**
  String get motionWalking;

  /// No description provided for @motionDriving.
  ///
  /// In en, this message translates to:
  /// **'🚗 driving'**
  String get motionDriving;

  /// No description provided for @raceAllHere.
  ///
  /// In en, this message translates to:
  /// **'🎉 Everyone\'s here!'**
  String get raceAllHere;

  /// No description provided for @atPlace.
  ///
  /// In en, this message translates to:
  /// **'{place, select, home{🏠 at home} work{💼 at work} school{🎓 at school} other{}}'**
  String atPlace(String place);

  /// No description provided for @placeName.
  ///
  /// In en, this message translates to:
  /// **'{place, select, home{Home} work{Work} school{School} other{}}'**
  String placeName(String place);

  /// No description provided for @myPlaces.
  ///
  /// In en, this message translates to:
  /// **'My places'**
  String get myPlaces;

  /// No description provided for @myPlacesDesc.
  ///
  /// In en, this message translates to:
  /// **'Home, work, school: friends see a label like \"🏠 at home\"'**
  String get myPlacesDesc;

  /// No description provided for @myPlacesInfo.
  ///
  /// In en, this message translates to:
  /// **'Your places stay on this phone and are never sent to the server. When you are within 150 m of one, friends see 🏠 / 💼 / 🎓 on your avatar and a label like \"at home\" on your card; they never see the place itself. Friends who see only your area do not get this label either.'**
  String get myPlacesInfo;

  /// No description provided for @placeNotSet.
  ///
  /// In en, this message translates to:
  /// **'Not set'**
  String get placeNotSet;

  /// No description provided for @placeSetHere.
  ///
  /// In en, this message translates to:
  /// **'I\'m here'**
  String get placeSetHere;

  /// No description provided for @placeSetHereHint.
  ///
  /// In en, this message translates to:
  /// **'Save your current location as {place}'**
  String placeSetHereHint(String place);

  /// No description provided for @placeRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get placeRemove;

  /// No description provided for @placeDistance.
  ///
  /// In en, this message translates to:
  /// **'Saved · {distance} away'**
  String placeDistance(String distance);

  /// No description provided for @placeYouAreHere.
  ///
  /// In en, this message translates to:
  /// **'Saved · you are here now'**
  String get placeYouAreHere;

  /// No description provided for @placeSaved.
  ///
  /// In en, this message translates to:
  /// **'{place} saved'**
  String placeSaved(String place);

  /// No description provided for @placeNeedsLocation.
  ///
  /// In en, this message translates to:
  /// **'Your location is not known yet. Is location permission on?'**
  String get placeNeedsLocation;

  /// Map strip shown only while a screen reader is on (D92).
  ///
  /// In en, this message translates to:
  /// **'Nearest: {name}, {where} · Open list'**
  String nearestFriendPill(Object name, Object where);

  /// No description provided for @friendsListPill.
  ///
  /// In en, this message translates to:
  /// **'Friends list, nearest first · Open'**
  String get friendsListPill;

  /// No description provided for @locationOffPill.
  ///
  /// In en, this message translates to:
  /// **'Location permission is off · Turn on'**
  String get locationOffPill;

  /// No description provided for @locationServiceOffPill.
  ///
  /// In en, this message translates to:
  /// **'Your phone\'s location is off · Turn on'**
  String get locationServiceOffPill;

  /// No description provided for @offlinePill.
  ///
  /// In en, this message translates to:
  /// **'Offline · changes will be sent when you\'re back online'**
  String get offlinePill;

  /// No description provided for @noFriendsTitle.
  ///
  /// In en, this message translates to:
  /// **'No friends yet'**
  String get noFriendsTitle;

  /// No description provided for @noFriendsBody.
  ///
  /// In en, this message translates to:
  /// **'Send your invite link or let the person next to you scan your QR code. If you know their exact email or phone number, you can search for that too.'**
  String get noFriendsBody;

  /// No description provided for @addByEmailOrPhone.
  ///
  /// In en, this message translates to:
  /// **'Search by email or phone'**
  String get addByEmailOrPhone;

  /// No description provided for @settingsAction.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsAction;

  /// No description provided for @replyComing.
  ///
  /// In en, this message translates to:
  /// **'I\'m coming 👋'**
  String get replyComing;

  /// No description provided for @replySent.
  ///
  /// In en, this message translates to:
  /// **'Sent ✓ {name} will see it in the app.'**
  String replySent(String name);

  /// No description provided for @replyUndo.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get replyUndo;

  /// No description provided for @replyFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t send: their status may have changed or ended.'**
  String get replyFailed;

  /// No description provided for @comingOne.
  ///
  /// In en, this message translates to:
  /// **'{name} is coming'**
  String comingOne(String name);

  /// No description provided for @comingTwo.
  ///
  /// In en, this message translates to:
  /// **'{a} and {b} are coming'**
  String comingTwo(String a, String b);

  /// No description provided for @comingMany.
  ///
  /// In en, this message translates to:
  /// **'{name} and {count} more are coming'**
  String comingMany(String name, int count);

  /// No description provided for @replyMeToo.
  ///
  /// In en, this message translates to:
  /// **'Me too {emoji}'**
  String replyMeToo(String emoji);

  /// No description provided for @meTooOne.
  ///
  /// In en, this message translates to:
  /// **'{name}: me too!'**
  String meTooOne(String name);

  /// No description provided for @meTooTwo.
  ///
  /// In en, this message translates to:
  /// **'{a} and {b}: me too!'**
  String meTooTwo(String a, String b);

  /// No description provided for @meTooMany.
  ///
  /// In en, this message translates to:
  /// **'{name} and {count} more: me too!'**
  String meTooMany(String name, int count);

  /// No description provided for @inviteLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t create your invite link. Check your connection and try again.'**
  String get inviteLoadFailed;

  /// No description provided for @raceMode.
  ///
  /// In en, this message translates to:
  /// **'🏁 Race mode'**
  String get raceMode;

  /// No description provided for @raceModeHint.
  ///
  /// In en, this message translates to:
  /// **'Everyone\'s arrival time and place are shown. On the way, your distance and ETA are shared in the background too.'**
  String get raceModeHint;

  /// No description provided for @raceSafety.
  ///
  /// In en, this message translates to:
  /// **'Drive safely: no speeding, follow traffic rules.'**
  String get raceSafety;

  /// No description provided for @raceArrivedCount.
  ///
  /// In en, this message translates to:
  /// **'{arrived} of {total} arrived'**
  String raceArrivedCount(int arrived, int total);

  /// No description provided for @raceWinner.
  ///
  /// In en, this message translates to:
  /// **'🥇 {name} arrived first · {time}'**
  String raceWinner(String name, String time);

  /// No description provided for @raceWinnerYou.
  ///
  /// In en, this message translates to:
  /// **'🥇 You arrived first · {time}'**
  String raceWinnerYou(String time);

  /// No description provided for @arrivedAtTime.
  ///
  /// In en, this message translates to:
  /// **'Arrived {time}'**
  String arrivedAtTime(String time);

  /// No description provided for @placeNth.
  ///
  /// In en, this message translates to:
  /// **'#{place}'**
  String placeNth(int place);

  /// No description provided for @raceArrivedSnack.
  ///
  /// In en, this message translates to:
  /// **'🏁 {name} arrived — #{place}'**
  String raceArrivedSnack(String name, int place);

  /// No description provided for @raceYouArrivedSnack.
  ///
  /// In en, this message translates to:
  /// **'🏁 You arrived — #{place}'**
  String raceYouArrivedSnack(int place);

  /// No description provided for @termsOfUse.
  ///
  /// In en, this message translates to:
  /// **'Terms of use'**
  String get termsOfUse;

  /// No description provided for @openSourceLicenses.
  ///
  /// In en, this message translates to:
  /// **'Open source licenses'**
  String get openSourceLicenses;

  /// No description provided for @exportData.
  ///
  /// In en, this message translates to:
  /// **'Download my data'**
  String get exportData;

  /// No description provided for @exportDataDesc.
  ///
  /// In en, this message translates to:
  /// **'All your data on the server in one file (JSON): profile, friends, requests, meetups, last location and status.'**
  String get exportDataDesc;

  /// No description provided for @exportPreparing.
  ///
  /// In en, this message translates to:
  /// **'Preparing your data…'**
  String get exportPreparing;

  /// No description provided for @exportFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t get your data. Check your internet connection and try again.'**
  String get exportFailed;

  /// No description provided for @readTerms.
  ///
  /// In en, this message translates to:
  /// **'Read the terms of use'**
  String get readTerms;

  /// No description provided for @consentTerms.
  ///
  /// In en, this message translates to:
  /// **'I have read and accept the terms of use.'**
  String get consentTerms;

  /// No description provided for @updateRequiredTitle.
  ///
  /// In en, this message translates to:
  /// **'Update required'**
  String get updateRequiredTitle;

  /// No description provided for @updateRequiredBody.
  ///
  /// In en, this message translates to:
  /// **'This version of Arkada is no longer supported. Your location sharing is paused until you update the app.'**
  String get updateRequiredBody;

  /// No description provided for @updateOpenStore.
  ///
  /// In en, this message translates to:
  /// **'Update in the store'**
  String get updateOpenStore;

  /// No description provided for @viewerNewOne.
  ///
  /// In en, this message translates to:
  /// **'{name} can now see your location'**
  String viewerNewOne(String name);

  /// No description provided for @viewerNewTwo.
  ///
  /// In en, this message translates to:
  /// **'{a} and {b} can now see your location'**
  String viewerNewTwo(String a, String b);

  /// No description provided for @viewerNewMany.
  ///
  /// In en, this message translates to:
  /// **'{name} and {count} more can now see your location'**
  String viewerNewMany(String name, int count);

  /// No description provided for @viewerReminder.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 person can see your location} other{{count} people can see your location}} · review'**
  String viewerReminder(int count);

  /// No description provided for @viewerDismiss.
  ///
  /// In en, this message translates to:
  /// **'Dismiss'**
  String get viewerDismiss;

  /// No description provided for @viewerAddedOn.
  ///
  /// In en, this message translates to:
  /// **'added {date}'**
  String viewerAddedOn(String date);

  /// No description provided for @viewerNewBadge.
  ///
  /// In en, this message translates to:
  /// **'New'**
  String get viewerNewBadge;

  /// No description provided for @whoSeesMeCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{Nobody} =1{1 person} other{{count} people}}'**
  String whoSeesMeCount(int count);

  /// No description provided for @consentCrash.
  ///
  /// In en, this message translates to:
  /// **'If the app crashes, the error details and device model are sent to Google Firebase Crashlytics so we can fix it. Your location, name, email and phone are not included. You can turn this off in Settings.'**
  String get consentCrash;

  /// No description provided for @crashReports.
  ///
  /// In en, this message translates to:
  /// **'Crash reports'**
  String get crashReports;

  /// No description provided for @crashReportsDesc.
  ///
  /// In en, this message translates to:
  /// **'If the app crashes, the error details and device information (model, system version) are sent to Google Firebase Crashlytics. Location, name, email and phone are not included.'**
  String get crashReportsDesc;

  /// No description provided for @appearance.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get appearance;

  /// No description provided for @themeSystem.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get themeSystem;

  /// No description provided for @themeLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get themeLight;

  /// No description provided for @themeDark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get themeDark;

  /// No description provided for @appearanceDesc.
  ///
  /// In en, this message translates to:
  /// **'App colors. The map has its own theme below.'**
  String get appearanceDesc;

  /// No description provided for @accentColor.
  ///
  /// In en, this message translates to:
  /// **'Accent color'**
  String get accentColor;

  /// No description provided for @accentColorDesc.
  ///
  /// In en, this message translates to:
  /// **'Buttons, selections and the ring around your avatar on the map.'**
  String get accentColorDesc;

  /// No description provided for @accentPink.
  ///
  /// In en, this message translates to:
  /// **'Pink'**
  String get accentPink;

  /// No description provided for @accentLavender.
  ///
  /// In en, this message translates to:
  /// **'Lavender'**
  String get accentLavender;

  /// No description provided for @accentMint.
  ///
  /// In en, this message translates to:
  /// **'Mint'**
  String get accentMint;

  /// No description provided for @accentPeach.
  ///
  /// In en, this message translates to:
  /// **'Peach'**
  String get accentPeach;

  /// No description provided for @accentSky.
  ///
  /// In en, this message translates to:
  /// **'Sky'**
  String get accentSky;

  /// No description provided for @accentLemon.
  ///
  /// In en, this message translates to:
  /// **'Lemon'**
  String get accentLemon;

  /// No description provided for @introSkip.
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get introSkip;

  /// No description provided for @introNext.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get introNext;

  /// No description provided for @introStart.
  ///
  /// In en, this message translates to:
  /// **'Get started'**
  String get introStart;

  /// No description provided for @intro1Title.
  ///
  /// In en, this message translates to:
  /// **'Your friends on the map'**
  String get intro1Title;

  /// No description provided for @intro1Body.
  ///
  /// In en, this message translates to:
  /// **'See the friends you accept on a live map, right where they are.'**
  String get intro1Body;

  /// No description provided for @intro2Title.
  ///
  /// In en, this message translates to:
  /// **'You\'re in control'**
  String get intro2Title;

  /// No description provided for @intro2Body.
  ///
  /// In en, this message translates to:
  /// **'Hide from everyone with ghost mode, or from just one person in Settings.'**
  String get intro2Body;

  /// No description provided for @intro3Title.
  ///
  /// In en, this message translates to:
  /// **'Meet up'**
  String get intro3Title;

  /// No description provided for @intro3Body.
  ///
  /// In en, this message translates to:
  /// **'Long-press the map to pick a meeting point and invite friends.'**
  String get intro3Body;

  /// No description provided for @intro4Title.
  ///
  /// In en, this message translates to:
  /// **'Ready?'**
  String get intro4Title;

  /// No description provided for @intro4Body.
  ///
  /// In en, this message translates to:
  /// **'First a short consent, then location permission. You always choose what you share and with whom.'**
  String get intro4Body;

  /// No description provided for @introPage.
  ///
  /// In en, this message translates to:
  /// **'Page {n} of {total}'**
  String introPage(int n, int total);

  /// No description provided for @mapTheme.
  ///
  /// In en, this message translates to:
  /// **'Map theme'**
  String get mapTheme;

  /// No description provided for @mapThemePastel.
  ///
  /// In en, this message translates to:
  /// **'Pastel'**
  String get mapThemePastel;

  /// No description provided for @mapThemeNight.
  ///
  /// In en, this message translates to:
  /// **'Night'**
  String get mapThemeNight;

  /// No description provided for @mapThemePaper.
  ///
  /// In en, this message translates to:
  /// **'Paper'**
  String get mapThemePaper;

  /// No description provided for @mapThemeContrast.
  ///
  /// In en, this message translates to:
  /// **'High contrast'**
  String get mapThemeContrast;

  /// No description provided for @mapThemeContrastSuggest.
  ///
  /// In en, this message translates to:
  /// **'Your phone uses increased contrast. Use it on the map too?'**
  String get mapThemeContrastSuggest;

  /// No description provided for @mapThemeContrastUse.
  ///
  /// In en, this message translates to:
  /// **'Use'**
  String get mapThemeContrastUse;

  /// No description provided for @autoNightMap.
  ///
  /// In en, this message translates to:
  /// **'Automatic night map'**
  String get autoNightMap;

  /// No description provided for @autoNightMapDesc.
  ///
  /// In en, this message translates to:
  /// **'Half an hour after sunset the map turns to Night, and back after sunrise. Times are worked out on your phone from your location.'**
  String get autoNightMapDesc;

  /// No description provided for @mapThemeOcean.
  ///
  /// In en, this message translates to:
  /// **'Ocean'**
  String get mapThemeOcean;

  /// No description provided for @mapThemeForest.
  ///
  /// In en, this message translates to:
  /// **'Forest'**
  String get mapThemeForest;

  /// No description provided for @mapThemeSunset.
  ///
  /// In en, this message translates to:
  /// **'Sunset'**
  String get mapThemeSunset;

  /// No description provided for @mapThemeNeon.
  ///
  /// In en, this message translates to:
  /// **'Neon'**
  String get mapThemeNeon;

  /// No description provided for @mapThemeAtlas.
  ///
  /// In en, this message translates to:
  /// **'Retro atlas'**
  String get mapThemeAtlas;

  /// No description provided for @mapThemeWinter.
  ///
  /// In en, this message translates to:
  /// **'Winter'**
  String get mapThemeWinter;

  /// No description provided for @seasonalMap.
  ///
  /// In en, this message translates to:
  /// **'Seasonal theme'**
  String get seasonalMap;

  /// No description provided for @seasonalMapDesc.
  ///
  /// In en, this message translates to:
  /// **'In the winter months (December–February; June–August in the southern hemisphere) the daytime map turns to Winter.'**
  String get seasonalMapDesc;

  /// No description provided for @snowfall.
  ///
  /// In en, this message translates to:
  /// **'Snowfall'**
  String get snowfall;

  /// No description provided for @snowfallDesc.
  ///
  /// In en, this message translates to:
  /// **'Light snow over the map when it\'s on Winter. Off when animations are turned off; uses a little more battery.'**
  String get snowfallDesc;

  /// No description provided for @pokeTitle.
  ///
  /// In en, this message translates to:
  /// **'Quick reaction'**
  String get pokeTitle;

  /// No description provided for @pokeWave.
  ///
  /// In en, this message translates to:
  /// **'Wave'**
  String get pokeWave;

  /// No description provided for @pokeHeart.
  ///
  /// In en, this message translates to:
  /// **'Heart'**
  String get pokeHeart;

  /// No description provided for @pokeLaugh.
  ///
  /// In en, this message translates to:
  /// **'Laugh'**
  String get pokeLaugh;

  /// No description provided for @pokeFire.
  ///
  /// In en, this message translates to:
  /// **'Fire'**
  String get pokeFire;

  /// No description provided for @pokeHug.
  ///
  /// In en, this message translates to:
  /// **'Hug'**
  String get pokeHug;

  /// No description provided for @pokeSend.
  ///
  /// In en, this message translates to:
  /// **'Send: {what}'**
  String pokeSend(String what);

  /// No description provided for @pokeSent.
  ///
  /// In en, this message translates to:
  /// **'{emoji} sent ✓ {name} will see it in the app.'**
  String pokeSent(String emoji, String name);

  /// No description provided for @pokeWait.
  ///
  /// In en, this message translates to:
  /// **'You just sent one. Wait a few seconds.'**
  String get pokeWait;

  /// No description provided for @pokeFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t send. Check your connection.'**
  String get pokeFailed;

  /// No description provided for @pokeFromOne.
  ///
  /// In en, this message translates to:
  /// **'{emoji} {name} sent you a reaction'**
  String pokeFromOne(String emoji, String name);

  /// No description provided for @pokeFromMany.
  ///
  /// In en, this message translates to:
  /// **'Reactions: {list}'**
  String pokeFromMany(String list);

  /// No description provided for @historyTitle.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get historyTitle;

  /// No description provided for @historyEntryDesc.
  ///
  /// In en, this message translates to:
  /// **'Your route and stops, on this phone only, for 7 days'**
  String get historyEntryDesc;

  /// No description provided for @historyInfo.
  ///
  /// In en, this message translates to:
  /// **'If you turn this on, your route and the places you stopped at are kept only on this phone. They are never sent to the server or shown to friends. Days older than 7 are deleted automatically.'**
  String get historyInfo;

  /// No description provided for @historyKeep.
  ///
  /// In en, this message translates to:
  /// **'Keep my daily route'**
  String get historyKeep;

  /// No description provided for @historyKeepDesc.
  ///
  /// In en, this message translates to:
  /// **'Only on this phone'**
  String get historyKeepDesc;

  /// No description provided for @historyPausedGhost.
  ///
  /// In en, this message translates to:
  /// **'Paused while ghost mode is on'**
  String get historyPausedGhost;

  /// No description provided for @historyToday.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get historyToday;

  /// No description provided for @historyYesterday.
  ///
  /// In en, this message translates to:
  /// **'Yesterday'**
  String get historyYesterday;

  /// No description provided for @historyEmpty.
  ///
  /// In en, this message translates to:
  /// **'Nothing recorded for this day yet. Your route appears here as you move.'**
  String get historyEmpty;

  /// No description provided for @historySummary.
  ///
  /// In en, this message translates to:
  /// **'{distance} · {stops, plural, =0{no stops} =1{1 stop} other{{stops} stops}}'**
  String historySummary(String distance, int stops);

  /// No description provided for @historyStop.
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get historyStop;

  /// No description provided for @historyStopTime.
  ///
  /// In en, this message translates to:
  /// **'{from}–{to} · {duration}'**
  String historyStopTime(String from, String to, String duration);

  /// No description provided for @historyRouteLabel.
  ///
  /// In en, this message translates to:
  /// **'Route drawing: {summary}'**
  String historyRouteLabel(String summary);

  /// No description provided for @historyClear.
  ///
  /// In en, this message translates to:
  /// **'Delete history'**
  String get historyClear;

  /// No description provided for @historyClearTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete your history?'**
  String get historyClearTitle;

  /// No description provided for @historyClearBody.
  ///
  /// In en, this message translates to:
  /// **'All routes kept on this phone will be deleted. This can\'t be undone.'**
  String get historyClearBody;

  /// No description provided for @historyOffTitle.
  ///
  /// In en, this message translates to:
  /// **'Turn off daily route?'**
  String get historyOffTitle;

  /// No description provided for @historyOffBody.
  ///
  /// In en, this message translates to:
  /// **'Recording stops and the routes kept on this phone are deleted.'**
  String get historyOffBody;

  /// No description provided for @historyOff.
  ///
  /// In en, this message translates to:
  /// **'Turn off'**
  String get historyOff;

  /// No description provided for @historyDeleted.
  ///
  /// In en, this message translates to:
  /// **'History deleted'**
  String get historyDeleted;

  /// Friend's battery (D116). charging: yes/no.
  ///
  /// In en, this message translates to:
  /// **'{charging, select, yes{⚡ {level}% · charging} other{🔋 {level}%}}'**
  String batteryLevel(String charging, String level);

  /// No description provided for @shareBattery.
  ///
  /// In en, this message translates to:
  /// **'Share my battery level'**
  String get shareBattery;

  /// No description provided for @shareBatteryDesc.
  ///
  /// In en, this message translates to:
  /// **'Friends who see your exact location see it, rounded to 5%'**
  String get shareBatteryDesc;

  /// Spoken (D117).
  ///
  /// In en, this message translates to:
  /// **'In {meters} meters, {instruction}'**
  String voiceInMeters(String meters, String instruction);

  /// Spoken (D117).
  ///
  /// In en, this message translates to:
  /// **'In {km} kilometers, {instruction}'**
  String voiceInKm(String km, String instruction);

  /// No description provided for @voiceArrived.
  ///
  /// In en, this message translates to:
  /// **'You have arrived.'**
  String get voiceArrived;

  /// No description provided for @voiceRerouted.
  ///
  /// In en, this message translates to:
  /// **'Rerouting.'**
  String get voiceRerouted;

  /// No description provided for @navVoiceOn.
  ///
  /// In en, this message translates to:
  /// **'Voice guidance: on'**
  String get navVoiceOn;

  /// No description provided for @navVoiceOff.
  ///
  /// In en, this message translates to:
  /// **'Voice guidance: off'**
  String get navVoiceOff;

  /// Title of the list of friends at the same spot on the map (D123).
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 friend here} other{{count} friends here}}'**
  String clusterTitle(int count);

  /// No description provided for @clusterHint.
  ///
  /// In en, this message translates to:
  /// **'Too close to tell apart on the map.'**
  String get clusterHint;

  /// No description provided for @circles.
  ///
  /// In en, this message translates to:
  /// **'Circles'**
  String get circles;

  /// No description provided for @circlesDesc.
  ///
  /// In en, this message translates to:
  /// **'Family, school… Filter the map, share with a whole group'**
  String get circlesDesc;

  /// No description provided for @circlesInfo.
  ///
  /// In en, this message translates to:
  /// **'Circles are only on this phone. Your friends don\'t see which circles they\'re in. Pick a circle in your friends list to see only those friends on the map.'**
  String get circlesInfo;

  /// No description provided for @circlesEmpty.
  ///
  /// In en, this message translates to:
  /// **'No circles yet. Create one, for example “Family”.'**
  String get circlesEmpty;

  /// No description provided for @circleNew.
  ///
  /// In en, this message translates to:
  /// **'New circle'**
  String get circleNew;

  /// No description provided for @circleName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get circleName;

  /// No description provided for @circleNameHint.
  ///
  /// In en, this message translates to:
  /// **'Family, School, Team…'**
  String get circleNameHint;

  /// No description provided for @circleIcon.
  ///
  /// In en, this message translates to:
  /// **'Icon'**
  String get circleIcon;

  /// No description provided for @circleLimit.
  ///
  /// In en, this message translates to:
  /// **'You can have up to 10 circles.'**
  String get circleLimit;

  /// No description provided for @circleMembers.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No one yet} =1{1 person} other{{count} people}}'**
  String circleMembers(int count);

  /// No description provided for @circleWho.
  ///
  /// In en, this message translates to:
  /// **'Who\'s in this circle?'**
  String get circleWho;

  /// No description provided for @circleShare.
  ///
  /// In en, this message translates to:
  /// **'Share my location with this circle'**
  String get circleShare;

  /// No description provided for @circleShareState.
  ///
  /// In en, this message translates to:
  /// **'{on} of {total} can see you'**
  String circleShareState(int on, int total);

  /// No description provided for @circleShareGhost.
  ///
  /// In en, this message translates to:
  /// **'Ghost mode is on: no one sees you right now.'**
  String get circleShareGhost;

  /// No description provided for @circleRename.
  ///
  /// In en, this message translates to:
  /// **'Edit name'**
  String get circleRename;

  /// No description provided for @circleDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete circle'**
  String get circleDelete;

  /// No description provided for @circleDeleteConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete “{name}”? Your friends and sharing settings stay as they are.'**
  String circleDeleteConfirm(String name);

  /// No description provided for @circleAll.
  ///
  /// In en, this message translates to:
  /// **'Everyone'**
  String get circleAll;

  /// No description provided for @circleEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit circles'**
  String get circleEdit;

  /// No description provided for @circleOnMapPill.
  ///
  /// In en, this message translates to:
  /// **'Only {name} on the map'**
  String circleOnMapPill(String name);

  /// No description provided for @circleNoFriends.
  ///
  /// In en, this message translates to:
  /// **'Add friends first; then you can put them in circles.'**
  String get circleNoFriends;

  /// No description provided for @chatSendLocation.
  ///
  /// In en, this message translates to:
  /// **'Send my location'**
  String get chatSendLocation;

  /// No description provided for @chatLocationConfirm.
  ///
  /// In en, this message translates to:
  /// **'Send your exact location to everyone in this meetup? It\'s deleted together with the meetup.'**
  String get chatLocationConfirm;

  /// No description provided for @chatLocationSend.
  ///
  /// In en, this message translates to:
  /// **'Send'**
  String get chatLocationSend;

  /// No description provided for @chatLocationText.
  ///
  /// In en, this message translates to:
  /// **'📍 My location'**
  String get chatLocationText;

  /// No description provided for @chatLocationUnknown.
  ///
  /// In en, this message translates to:
  /// **'Your location isn\'t known yet.'**
  String get chatLocationUnknown;

  /// No description provided for @chatLocationGhost.
  ///
  /// In en, this message translates to:
  /// **'Ghost mode is on: turn it off to send your location.'**
  String get chatLocationGhost;

  /// No description provided for @actionFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t do that. Check your connection and try again.'**
  String get actionFailed;

  /// No description provided for @alertRequestTitle.
  ///
  /// In en, this message translates to:
  /// **'Friend request'**
  String get alertRequestTitle;

  /// No description provided for @alertRequestBody.
  ///
  /// In en, this message translates to:
  /// **'{name} wants to add you as a friend'**
  String alertRequestBody(String name);

  /// No description provided for @alertInviteTitle.
  ///
  /// In en, this message translates to:
  /// **'Meetup invite'**
  String get alertInviteTitle;

  /// No description provided for @alertInviteBody.
  ///
  /// In en, this message translates to:
  /// **'{name} invited you: {title}'**
  String alertInviteBody(String name, String title);

  /// No description provided for @alertMessageBody.
  ///
  /// In en, this message translates to:
  /// **'Sent you a message'**
  String get alertMessageBody;

  /// No description provided for @alertPokeBody.
  ///
  /// In en, this message translates to:
  /// **'Sent you {emoji}'**
  String alertPokeBody(String emoji);

  /// No description provided for @alertComingBody.
  ///
  /// In en, this message translates to:
  /// **'Is coming 👋'**
  String get alertComingBody;

  /// No description provided for @alertMeTooBody.
  ///
  /// In en, this message translates to:
  /// **'Said \"me too\" to your status'**
  String get alertMeTooBody;

  /// No description provided for @settingsEventAlerts.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get settingsEventAlerts;

  /// No description provided for @settingsEventAlertsSub.
  ///
  /// In en, this message translates to:
  /// **'Requests, invites, messages and pokes while the app is in the background'**
  String get settingsEventAlertsSub;

  /// No description provided for @offlineMapsTitle.
  ///
  /// In en, this message translates to:
  /// **'Offline maps'**
  String get offlineMapsTitle;

  /// No description provided for @offlineMapsEntryDesc.
  ///
  /// In en, this message translates to:
  /// **'See the map without internet'**
  String get offlineMapsEntryDesc;

  /// No description provided for @offlineMapsIntro.
  ///
  /// In en, this message translates to:
  /// **'Save the map of the area around you to your phone: it still shows when there\'s no internet (on the metro, abroad). Friends\' locations and directions still need internet.'**
  String get offlineMapsIntro;

  /// No description provided for @offlineDownloadHere.
  ///
  /// In en, this message translates to:
  /// **'Download the area around me'**
  String get offlineDownloadHere;

  /// No description provided for @offlineDownloadSize.
  ///
  /// In en, this message translates to:
  /// **'About 20 × 20 km · ~{mb} MB · Wi-Fi recommended'**
  String offlineDownloadSize(int mb);

  /// No description provided for @offlineDownloading.
  ///
  /// In en, this message translates to:
  /// **'Downloading… {percent}%'**
  String offlineDownloading(int percent);

  /// No description provided for @offlineDownloadMap.
  ///
  /// In en, this message translates to:
  /// **'Download the area shown on the map'**
  String get offlineDownloadMap;

  /// No description provided for @offlineAreaMapName.
  ///
  /// In en, this message translates to:
  /// **'Area chosen on the map'**
  String get offlineAreaMapName;

  /// No description provided for @offlineAreaName.
  ///
  /// In en, this message translates to:
  /// **'Around my location'**
  String get offlineAreaName;

  /// No description provided for @offlineDone.
  ///
  /// In en, this message translates to:
  /// **'Area downloaded: the map works offline here.'**
  String get offlineDone;

  /// No description provided for @offlineNone.
  ///
  /// In en, this message translates to:
  /// **'No areas downloaded yet.'**
  String get offlineNone;

  /// No description provided for @offlineIncomplete.
  ///
  /// In en, this message translates to:
  /// **'incomplete'**
  String get offlineIncomplete;

  /// No description provided for @offlineDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete this area?'**
  String get offlineDeleteTitle;

  /// No description provided for @offlineDeleteBody.
  ///
  /// In en, this message translates to:
  /// **'The map of this area is removed from your phone. With internet the map shows as usual.'**
  String get offlineDeleteBody;

  /// No description provided for @offlineDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get offlineDelete;

  /// No description provided for @offlineAreaSize.
  ///
  /// In en, this message translates to:
  /// **'{mb} MB'**
  String offlineAreaSize(String mb);

  /// No description provided for @alertArrivedBody.
  ///
  /// In en, this message translates to:
  /// **'Arrived at the meetup: {title}'**
  String alertArrivedBody(String title);

  /// No description provided for @alertFriendTitle.
  ///
  /// In en, this message translates to:
  /// **'New friend'**
  String get alertFriendTitle;

  /// No description provided for @alertFriendBody.
  ///
  /// In en, this message translates to:
  /// **'{name} accepted your request'**
  String alertFriendBody(String name);

  /// No description provided for @appVersion.
  ///
  /// In en, this message translates to:
  /// **'Version {version}'**
  String appVersion(String version);

  /// No description provided for @meetupWhen.
  ///
  /// In en, this message translates to:
  /// **'When?'**
  String get meetupWhen;

  /// No description provided for @meetupWhenNow.
  ///
  /// In en, this message translates to:
  /// **'Now'**
  String get meetupWhenNow;

  /// No description provided for @meetupWhenPick.
  ///
  /// In en, this message translates to:
  /// **'Pick a time'**
  String get meetupWhenPick;

  /// No description provided for @meetupStartsLabel.
  ///
  /// In en, this message translates to:
  /// **'Starts {when}'**
  String meetupStartsLabel(String when);

  /// No description provided for @whenToday.
  ///
  /// In en, this message translates to:
  /// **'today at {time}'**
  String whenToday(String time);

  /// No description provided for @whenTomorrow.
  ///
  /// In en, this message translates to:
  /// **'tomorrow at {time}'**
  String whenTomorrow(String time);

  /// No description provided for @whenOn.
  ///
  /// In en, this message translates to:
  /// **'{date} at {time}'**
  String whenOn(String date, String time);

  /// No description provided for @meetupDurationFromStart.
  ///
  /// In en, this message translates to:
  /// **'Counted from the start time.'**
  String get meetupDurationFromStart;

  /// No description provided for @alertStartsSoonBody.
  ///
  /// In en, this message translates to:
  /// **'Starts at {time} · time to head out'**
  String alertStartsSoonBody(String time);

  /// No description provided for @whatsNewTitle.
  ///
  /// In en, this message translates to:
  /// **'What\'s new'**
  String get whatsNewTitle;

  /// No description provided for @whatsNewOk.
  ///
  /// In en, this message translates to:
  /// **'Great'**
  String get whatsNewOk;

  /// No description provided for @whatsNewEntry.
  ///
  /// In en, this message translates to:
  /// **'What\'s new'**
  String get whatsNewEntry;

  /// No description provided for @whatsNewEntryDesc.
  ///
  /// In en, this message translates to:
  /// **'What came in recent versions'**
  String get whatsNewEntryDesc;

  /// No description provided for @whatsNewScheduledTitle.
  ///
  /// In en, this message translates to:
  /// **'Plan meetups ahead'**
  String get whatsNewScheduledTitle;

  /// No description provided for @whatsNewScheduledBody.
  ///
  /// In en, this message translates to:
  /// **'Set a meetup for 7 pm; you get a reminder 15 minutes before it starts.'**
  String get whatsNewScheduledBody;

  /// No description provided for @whatsNewShortcutsTitle.
  ///
  /// In en, this message translates to:
  /// **'Icon shortcuts'**
  String get whatsNewShortcutsTitle;

  /// No description provided for @whatsNewShortcutsBody.
  ///
  /// In en, this message translates to:
  /// **'Long-press the Arkada icon: ghost mode, meetups, friends.'**
  String get whatsNewShortcutsBody;

  /// No description provided for @whatsNewOfflineTitle.
  ///
  /// In en, this message translates to:
  /// **'Offline maps'**
  String get whatsNewOfflineTitle;

  /// No description provided for @whatsNewOfflineBody.
  ///
  /// In en, this message translates to:
  /// **'Download where you are or where you\'re going; the map works without internet.'**
  String get whatsNewOfflineBody;

  /// No description provided for @whatsNewAlertsTitle.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get whatsNewAlertsTitle;

  /// No description provided for @whatsNewAlertsBody.
  ///
  /// In en, this message translates to:
  /// **'While the app is in the background, requests, invites, messages and pokes reach your phone.'**
  String get whatsNewAlertsBody;

  /// No description provided for @whatsNewNavTitle.
  ///
  /// In en, this message translates to:
  /// **'Live directions'**
  String get whatsNewNavTitle;

  /// No description provided for @whatsNewNavBody.
  ///
  /// In en, this message translates to:
  /// **'Tap Start: the camera follows you and turns are spoken aloud.'**
  String get whatsNewNavBody;

  /// No description provided for @meetupShare.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get meetupShare;

  /// No description provided for @meetupShareText.
  ///
  /// In en, this message translates to:
  /// **'Let\'s meet: {title}'**
  String meetupShareText(String title);
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'tr'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'tr':
      return AppLocalizationsTr();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
