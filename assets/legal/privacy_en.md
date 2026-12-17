# Privacy Policy

Version 4 · December 2026

This policy explains which personal data the Arkada app processes, why and how, under the Turkish Personal Data Protection Law No. 6698 (KVKK) and the EU General Data Protection Regulation (GDPR).

## 1. Controller

The developer of Arkada is the data controller. Contact: {{contact}}.

## 2. What we process

- **Account:** your email address or phone number, kept only in Google Firebase Authentication for sign-in. There is no password: when you sign in we text you a code or email you a one-time sign-in link. Google sends the SMS and the email, so your number or address goes to Google and to the carriers that deliver the SMS.
- **Profile:** your display name, optional profile photo, emoji and color. People who know your user ID (your friends, people who send you a request, people in the same meetup) can see them.
- **Friend lookup record:** a one-way hash (SHA-256) of your verified email and phone. Only someone who knows your exact address or number can find you. The user list is not open to anyone.
- **Location:** while sharing is on, **only your latest location**: latitude, longitude, accuracy, heading, speed and time. No location history is kept on the server; each new location overwrites the previous one. If you are at one of your saved places (home, work, school), only which one ("at home") is added; the place itself is not.
- **Approximate location:** if you chose "Area only" for a friend, your location rounded to the centre of an area of about 1 km, and the time. No accuracy, heading or speed. It is written only while you have such a friend and deleted when you remove the choice.
- **Battery:** if you turned on **Share my battery level** in Settings, your phone's battery level (rounded to 5%) and whether it is charging, sent with your location. Only friends who see your exact location see it; friends you chose "Area only" for do not. Off by default; turning it off removes it right away.
- **Mock location flag:** if your phone takes its location from a mock location app (Android "mock location", iOS software simulation), a flag saying so is sent with your location. Friends who see your exact location see "location not verified" on your card. It goes away when your real location is used again.
- **Friends and requests:** who you are friends with, who you share your location with, and the requests you send and receive (with the sender's and recipient's names).
- **Your invite links:** the code of the invite link you create, your user ID and your display name. Whoever receives the link (or QR code) sees these and can send you a friend request; the link does not make anyone your friend by itself.
- **Status:** your optional "what I'm doing" status (for example "Reading", "Free, come join!" or your own text of up to 80 characters), its emoji and duration.
- **Status replies:** when you answer a friend's "Free" status with "I'm coming 👋" or another status with "Me too": who gave which reply to which status and when. A reply has no text and no location.
- **Quick reactions:** when you send a friend 👋 ❤️ 😂 🔥 🤗: which reaction you sent to whom and when. Only the latest reaction per person is kept; it has no text and no location.
- **Meetups:** title, meeting point, end time, invitees, their answers, the remaining distance and estimated arrival time, and when you arrived at the point. Your arrival time is recorded once when you come within 75 meters of the point of a meetup you accepted, and the people in the meetup can see it; it is not recorded in ghost mode. If you accept a meetup in **race mode**, your remaining distance and estimated arrival time are shared with the people in it while you're on the way, also with the app in the background if background sharing is on. Your location itself (coordinates) is never shared in a meetup.
- **Meetup chat:** the messages you write in a meetup's chat (up to 500 characters), your name and when you sent them. If you tap "Send my location" and confirm, your exact location at that moment is sent as a message too (location card). Messages are deleted automatically together with the meetup, 1 day after it ends. If you report a message, its text is added to your report.
- **One-to-one chat:** the messages you write to a friend (up to 500 characters; including a location card if you confirm one), your name, when you sent them and who you wrote to. To show "new message" to both of you, we also store who you last wrote with and when. Messages are deleted automatically after 7 days.
- **Blocks and reports:** the people you blocked (only you can see this list) and the reports you send (who, why, and your optional note). The person you report can't see your report.
- **Consent record:** which version of this policy you accepted, when, in which language, and that you confirmed you are at least 13.
- **Crash reports:** if the app crashes or hits an unexpected error, the error details (where in the code it happened), device model, operating system and app version, diagnostic information such as memory and disk state, and a random identifier specific to this installation of the app. Your location, name, email, phone and user ID are not included. You can turn this off in Settings → **Crash reports**.
- **Settings on your device:** the home, work and school locations you save on the "My places" screen, the circles you set up on the "Circles" screen (their names and which friends are in them; your friends don't see which circles they're in), language, map view, background sharing preference and the list of friends you know can see your location (to warn you when someone new is added) stay on your phone. If you turn on **"Today"**, your route and the places you stopped at over the last 7 days are also kept only on your phone: they are never sent to us or to your friends, days older than 7 are deleted automatically, and turning it off deletes them all. Whether ghost mode is on is also stored in your profile, so your friends know they can't see you.

We use no advertising, analytics or tracking tools; we use Firebase Crashlytics only to find and fix crashes. We don't sell your data or share it for advertising.

## 3. Purposes and legal bases

- Creating your account and identifying you: performance of a contract (KVKK art. 5/2-c, GDPR art. 6(1)(b)).
- Sharing your location only with friends you choose, meetups and directions: **your explicit consent** (KVKK art. 5/1, GDPR art. 6(1)(a)).
- Processing on servers outside Turkey: **your explicit consent** (KVKK art. 9).
- Finding and fixing crashes (crash reports): **your explicit consent** (KVKK art. 5/1 and art. 9, GDPR art. 6(1)(a)). You can withdraw it at any time in Settings.
- Security, abuse prevention, handling blocks and reports: legitimate interest (KVKK art. 5/2-f, GDPR art. 6(1)(f)).

## 4. Who can see what

- **Your location:** only friends you accepted and still share with. Turn it off at any time with ghost mode or the "Who sees my location" screen. A friend you set to "Area only" on the same screen cannot see your exact location, only an area of about 1 km.
- **Your status:** friends who can see your location (same rule as location; if you hide your location from someone, they can't see your status either). With **Who sees it** in the status window you can hide your status from some friends, or from everyone outside a circle; they still see your location.
- **Your "I'm coming" or "Me too" reply:** only the friend you replied to. Someone who can't see your status can't reply to it.
- **Your quick reaction:** only the friend you sent it to. Someone who isn't your friend can't send you one.
- **Your meetup chat messages** (including any location card you send): only the people invited to that meetup, even if they aren't your friends. You can delete your message at any time; the meetup's owner can delete it too.
- **Your one-to-one chat messages:** only the friend you wrote to. If you stop being friends, neither of you can read that chat any more; you can still delete your own messages.
- **Your profile:** users who know your user ID (friends, people who sent you a request, people in the same meetup).
- **Nobody** can see your email address or phone number in the app.

## 5. Service providers and international transfers

- **Google Firebase** (Google Ireland Ltd. / Google LLC): sign-in, database, crash reports (Crashlytics) and app verification (App Check). Data is stored and processed on Google servers outside Turkey.
- **OpenFreeMap:** map images. When your phone downloads map tiles, this service sees your IP address. Your location is not sent; only the map area being viewed is known.
- **OpenRouteService** (HeiGIT gGmbH, Germany): when you ask for directions, the start and end points are sent to this service. As a fallback for place search, the search text and an approximate area may also be sent.
- **Photon** (komoot GmbH, Germany): when you search for a place on the map, the search text (or the kind you picked, e.g. cafés) and the approximate area to search are sent to this service. The area is your location rounded to about 1 km, or the map area you're looking at if you search somewhere else. Your exact location and identity are not sent; results are sorted by distance on your phone. When you download an offline map, the centre of the area, rounded the same way to about 1 km, is also sent to name the area (e.g. "Kadıköy, İstanbul").
- **Overpass API** (OpenStreetMap data, Germany): when you open the card of a place such as a café or shop from search results, only that place's OpenStreetMap ID is sent to this service to look up its opening hours. Your location, your search and your identity are not sent; the service only sees your IP address.
- **Google Maps:** only when you tap "Open in Google Maps" or "Public transport", the coordinates of the chosen place and (for public transport) your current position are passed to the Google Maps app or website. From then on Google's privacy policy applies.

These transfers rely on your explicit consent under KVKK art. 9. Without it you can't use the app, because location sharing doesn't work without these services.

## 6. Retention

- **Latest location and approximate location:** overwritten by each new location. Deleted when you turn on ghost mode, when you sign out and when you delete your account. Deleted automatically if not updated for 7 days.
- **Status:** hidden from friends when the time you chose (at most 24 hours) is up, and deleted from the server automatically. Deleted immediately when you clear it, sign out or delete your account.
- **Status replies:** deleted automatically at most 1 hour after the status they answer ends. Deleted immediately when you undo the reply, when the status owner clears their status or signs out, and when you delete your account.
- **Quick reactions:** deleted automatically 1 day after they are sent. When you delete your account, the reactions sent to you and the latest ones you sent to your friends are deleted immediately.
- **Profile, friends, meetups, requests, block list, reports you sent and consent record:** kept while your account exists and deleted when you delete it.
- **Reports about you:** kept until the review of possible abuse is finished. Meetups and their chats are deleted automatically 1 day after they end, one-to-one chat messages after 7 days, and unanswered friend requests after 30 days.
- **Invite links:** valid for 48 hours, then deleted automatically. Deleted immediately when you create a new link or delete your account.
- **Crash reports:** kept by Google for 90 days, then deleted. When you turn them off in Settings, reports waiting on your phone are deleted without being sent.
- **Settings on your device:** removed when you uninstall the app.
- App data is not included in your phone's cloud backup.

## 7. Your rights

Under KVKK art. 11 and the GDPR you can: learn whether your data is processed, request information, ask for correction or deletion, learn which third parties receive it, object, claim compensation for damage, and withdraw consent.

- **Correction:** change your name, photo and emoji in Settings.
- **Access and portability:** Settings → **Download my data** gives you all your data on the server (profile, friends, requests, meetups, the meetup and one-to-one chat messages you wrote, last location and approximate location, status) in one file (JSON). The file is created only on your phone; you choose where to send it.
- **Deletion:** Settings → **Delete my account** permanently deletes all your data and your account.
- **Withdrawing consent:** turn on ghost mode or stop sharing per friend to stop location sharing at once. You can turn off crash reports in Settings. To withdraw consent entirely, delete your account.
- Other requests: {{contact}}. We answer within 30 days. You may also complain to the Turkish Personal Data Protection Authority or your local data protection authority.

## 8. Security

- All connections are encrypted (HTTPS/TLS).
- Database access rules open each record only to the people who need it and are enforced on the server.
- App verification (Firebase App Check): the server checks that requests come from the unmodified Arkada app. For this your phone gets an attestation result from Google Play Integrity on Android or Apple DeviceCheck on iPhone. The result doesn't identify you and is used only to prevent abuse.
- Your email and phone are not stored in your profile.

## 9. Age limit

Arkada is not for children under 13. We delete accounts we learn belong to someone under 13.

## 10. Changes

If this policy changes materially, the app shows you the new version and asks for your consent again.
