# Getting a Party Roller beta onto TestFlight

These are the steps only you can do, because they use your Apple Developer account.
Everything else (version 1.0 build 1, app icon, privacy manifest, export compliance
key, signing file) is already in the project. Plan on an hour for the first upload,
plus Apple's review of the first external beta.

You need a Mac with Xcode 16 or later and a paid Apple Developer Program membership
($99 a year).

## 1. Choose and register the bundle ID

The bundle ID can't be changed after the first upload. A reverse domain you own is
usual, for example `com.yourdomain.partyroller`.

1. Go to developer.apple.com > Account > Certificates, Identifiers & Profiles > Identifiers.
2. Press **+**, choose **App IDs**, then **App**.
3. Description: `Party Roller`. Bundle ID: **Explicit**, your chosen ID. No capabilities
   are needed. Press **Continue**, then **Register**.
4. On the Membership details page of your account, note your 10-character **Team ID**.

## 2. Put them in the project

In the repository's `ios/Config` folder, copy `Signing.local.xcconfig.example` to
`Signing.local.xcconfig` and set both lines:

```
PRODUCT_BUNDLE_IDENTIFIER = com.yourdomain.partyroller
DEVELOPMENT_TEAM = ABCDE12345
```

This file is ignored by git, so your team ID stays on your Mac.

## 3. Open and run it once

1. Open `ios/PartyRoller.xcodeproj` in Xcode. If Xcode isn't signed in, use
   Xcode > Settings > Accounts and add your Apple ID.
2. Select the PartyRoller target > **Signing & Capabilities**. Leave **Automatically
   manage signing** on; the team and bundle ID should show the values from step 2.
3. Run it on a simulator, then on your iPhone (plug it in or pair it, and turn on
   Developer Mode on the phone if iOS asks). Roll a party, open a character, save it,
   share a code and a PDF. This is the first time the app runs anywhere but CI's simulator.

## 4. Create the app in App Store Connect

1. appstoreconnect.apple.com > **Apps** > **+** > **New App**.
2. Platform **iOS**; Name: the store name (must be unique across the App Store; keep
   "D&D", "AD&D" and "Dungeons & Dragons" out of it); Primary language; Bundle ID: the
   one from step 1; SKU: anything, such as `partyroller`; User access: Full access.
   The name can be changed later, so "Party Roller" is fine for the beta if it's free.

## 5. Archive and upload

1. In Xcode's toolbar, set the run destination to **Any iOS Device (arm64)**.
2. **Product > Archive**. When it finishes, the Organizer window opens.
3. Select the archive > **Distribute App** > **TestFlight & App Store** (not "TestFlight
   Internal Only", which can't go to testers outside your team) > **Distribute**.
   Let Xcode manage signing and the build number.
4. Wait for the email saying the build has finished processing (it then shows under the
   TestFlight tab). Export compliance is already answered by the `ITSAppUsesNonExemptEncryption`
   key, so there's no question to answer.

## 6. Invite your gaming group

Your group are **external testers** (internal testers must be users on your App Store
Connect team). The first build of each version goes through Beta App Review.

1. App Store Connect > your app > **TestFlight** > **Test Information**:
   - Beta App Description (required): see the text below.
   - Feedback Email: where testers' feedback goes.
   - Privacy Policy URL, if asked: the GitHub page for `ios/PRIVACY.md`.
   - Beta App Review information: your name, phone and email. No sign-in is needed.
2. **External Testing** > **+** > create a group, such as "Gaming group".
3. Add the build to the group, fill in **What to Test** (text below), and submit it for review.
4. Once approved, add testers by email, or turn on a **public link** and send it to the
   group. Each tester installs Apple's TestFlight app and opens the invite.

### Beta App Description

> Party Roller rolls complete 2nd Edition fantasy roleplaying characters, a whole party at
> a time, at any level from 1 to 20. Lock any part of a character and re-roll the rest,
> keep a roster with notes, share a character with a short code, and export a PDF
> character sheet. Works offline, with no account. Unofficial fan tool, not affiliated
> with Wizards of the Coast.

### What to Test

> Please use Party Roller at your next session. Roll a party at your table's level, open
> a few characters, lock what you like and re-roll the rest. Save characters, add notes,
> and send a share code to another tester: Roster > Enter share code should rebuild the
> identical character. Export a PDF sheet and try printing it. Tell us about anything that
> looks wrong under the 2nd Edition rules, anything hard to read or tap, and anything you
> missed. Take a screenshot in the app to send feedback through TestFlight.

## 7. Each new beta

Raise the build number (Xcode does it if you let it manage the version when distributing,
or change `CURRENT_PROJECT_VERSION` in the project), then repeat step 5 and add the build
to the group. Later builds of the same version usually skip the full review.

## Screenshots

TestFlight doesn't need them; the App Store listing (week 7) does. Every CI run on the
`swift` workflow saves them as the `party-roller-screenshots` artifact (Actions > the run
> Artifacts), at App Store Connect's required iPhone size, as PNG and JPEG. To make them
on your Mac instead, run `ios/scripts/screenshots.sh`; they land in `ios/screenshots/`.
Files starting `review-` are for checking large text and dark mode, not for the store.
