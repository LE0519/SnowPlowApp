# SnowPlowApp

A native iPhone app for a snow-plowing company. Drivers clock in, the phone notices when they arrive at a customer's property, marks the job in progress, and checks it off when they leave. Jobs, hours, and storm reports sync between phones through the cloud. It keeps working with poor or no cell service.

**Status (December 2026):** working on the owner's phone and installed through TestFlight. Not yet tested with a second phone or in a real storm with a crew.

## What it does

**Home tab.** With no storm running: a big Start Storm button, the last storm's summary (tap it for the full report), and a Tools grid. During a storm: the storm clock and progress, your clock-in status (with the property you're currently at and its timer), the top priority properties, tools, and End Storm (which asks for the snowfall).

**Jobs tab.** Every property for the current storm with large Done buttons. Priority properties sit on top. Swipe a finished job for Again (a second visit) or Undo. Tap any past storm for its report.

**Storm report.** Start, end, length, snowfall; percent of properties done; automatic versus manual check-offs; each person's hours, jobs, and jobs per hour; priority deadlines (on time or not); every completed job with time on site; jobs still in progress; properties not done.

**Customers tab.** Name (optional), notes, and one or more properties. Address suggestions while typing, or Use my current location to drop a pin where you stand. Each property has an arrival circle (30 to 500 m, new ones start at 75 m by default), an optional Priority flag, and an optional "must be done by" time. Drivers see customers read-only.

**Map tab.** Pins and circles for every property, your own location, green check for done, blue clock for in progress, orange star for unfinished priority.

**Settings tab.** Team and account, driver name, time at property, new circle size, a button that shrinks overlapping circles, route planning options, and the shop location.

## Automatic check-off

- Runs only while a storm is active and the person is clocked in.
- Ignores GPS readings worse than 50 m.
- After the phone stays inside a property's circle for the set time (default 3 minutes), the property becomes **In progress**. It becomes **Done** when the phone leaves the circle. Once inside, the circle counts as 25% bigger so GPS drift at the edge doesn't reset anything.
- If circles overlap, the closest property is used. One automatic visit per property per storm. Repeat visits use the manual Again swipe.
- Clocking out, stopping GPS, or ending the storm finishes any visit still in progress. The Finish button on the Jobs tab does the same by hand.
- Each automatic visit records arrival and departure times. The app learns plow times from those.
- The app has to be **running**. Locking the phone or switching apps is fine. Swiping it away in the app switcher stops GPS watching.
- Restart watching: while a storm is active the app also asks iOS to relaunch it after a close (the 20 closest unfinished properties plus significant movement). This needs Location set to **Always**, and it is untested in real storms. Keep using the manual Done button as a backup.
- Circles that overlap a neighbor shrink automatically when a location is set, never below 30 m. Small circles need good GPS, so 40 to 50 m or more is safer unless properties are very close together.

## Hours

Clock In and Clock Out on Home. Starting a storm clocks you in. Clocking in turns GPS on for that phone. Ending a storm clocks out anyone still clocked in. The owner sees every driver's hours by latest storm, 7 days, 30 days, or all time, can fix any shift, and can export a spreadsheet file (CSV). Drivers see only their own hours.

## Plow times and route planner

- **Plow times** (owner): per-property typical time learned from automatic visits.
- **Storm size curve:** snow up to the light-snow limit (default 2 in) takes the same time at each property. Above that, each extra inch adds a share of the time (default 12%). After at least 3 heavy-snow visits from properties also timed in light snow, the app replaces the guess with learned numbers. Both numbers are in Settings.
- **Route planner:** takes the unfinished properties and expected snowfall, puts priority deadlines first, and shows arrival times, whether each deadline looks reachable, a map with numbered stops, and real road routes from Apple Maps. Drive times use Apple's road times multiplied by a winter slowdown setting (default 150%).
- **Several trucks (up to 4):** planned together, so whichever truck is free first takes the next best property. Each truck has its own starting point (My location, the shop, wherever works best, or any property) and a "leaves in" delay. Each truck has its own color. Routes can be shared as text, and each stop has a Directions button that opens Apple Maps navigation.
- Until the app has learned real times, it uses a flat guess per property (default 10 minutes, in Settings).

## Accounts and teams

- Email and password accounts through Firebase. A verification email is sent at sign-up, and creating or joining a team is blocked until the email is verified. Existing team members aren't blocked.
- A **team** has one owner and any number of drivers. The owner creates the team and gets a 6-character join code, with a Share invite button and a way to make a new code. Drivers create an account and join with the code.
- **Owner:** full access. **Driver:** can run storms, clock in and out, and check jobs off, but can't edit customers or properties.
- The owner can see the people list and remove a driver. A removed driver's phone keeps the copy it already has.
- Signing out of a team clears that phone's local copy (it stays in the cloud). Tap Sync now first.

## Tech

- Swift and SwiftUI, iOS 17 or newer, iPhone only
- SwiftData for storage on the phone (the phone's copy is used first)
- MapKit (maps, address suggestions, road routes) and CoreLocation (GPS, region monitoring)
- Firebase Authentication (email and password) and Cloud Firestore. Firebase iOS SDK 12.19.3, pinned in `project.yml`
- XcodeGen builds the Xcode project from `project.yml`
- GitHub Actions builds the app on a GitHub Mac (no Mac needed)

## Build, install, and TestFlight

Bundle ID: `com.snowplowapp.app`. App name under the icon: set by `CFBundleDisplayName` in `project.yml`.

**Workflows** (`.github/workflows/`), both on `macos-26-intel` (GitHub's regular arm64 Macs had long queues):

- `build.yml` runs on every commit and makes an unsigned `.ipa` (older Sideloadly route). In Sideloadly, uncheck "Use automatic bundle ID" and type the bundle ID.
- `testflight.yml` runs only by hand: Actions tab, TestFlight upload, Run workflow. It removes leftover development certificates, builds a signed archive, and uploads to TestFlight. Always start a fresh run. Re-run repeats the old file.

**GitHub secrets for TestFlight** (Settings, Secrets and variables, Actions): `APPLE_TEAM_ID`, `ASC_KEY_ID`, `ASC_ISSUER_ID`, `ASC_PRIVATE_KEY` (the full `.p8` file, including the BEGIN and END lines). The key needs the **Admin** role. If you make a new key, update the Key ID and private key.

**Apple side (done):** paid developer account, app ID registered, app created in App Store Connect, iPhone UDID registered. App icon lives in `SnowPlowApp/Assets.xcassets/AppIcon.appiconset/AppIcon.png` (1024 x 1024, PNG, no transparency).

**TestFlight:** internal testing only, up to 100 testers who must be App Store Connect users (Marketing or Developer role). Builds expire after 90 days, so run TestFlight upload at least every couple of months. Updating the app means: commit, run TestFlight upload, then update from the TestFlight app.

**Heads up:** Apple will require the iOS 27 SDK (Xcode 27) for uploads starting April 2027. GitHub has an `xcode-27` runner label in preview. Change the runner label before then.

## Files

Top level: `project.yml` (project settings, Firebase package, permissions, icon), `README.md`, `.github/workflows/build.yml`, `.github/workflows/testflight.yml`. `Info.plist` is generated during the build and isn't committed.

Inside `SnowPlowApp/`:

| File | Purpose |
|---|---|
| `SnowPlowMain.swift` | App start. Opens the database, starts Firebase, GPS, sync, and accounts (so they also work when iOS relaunches the app) |
| `ContentView.swift` | The five tabs |
| `Customer.swift`, `Property.swift`, `Storm.swift`, `ServiceRecord.swift`, `Shift.swift` | The data. A ServiceRecord is one visit, a Shift is one clock-in period |
| `HomeView.swift`, `StormView.swift`, `StormDetailView.swift` | Home, the Jobs tab, and storm reports |
| `CustomerListView.swift`, `NewCustomerView.swift`, `CustomerEditView.swift` | Customer screens |
| `AddressField.swift` | Address box: suggestions, current location pin, map location |
| `PropertyMapView.swift` | Map tab |
| `SettingsView.swift`, `ShopLocationView.swift` | Settings and the shop location |
| `AccountView.swift`, `AuthService.swift` | Accounts, teams, email verification |
| `HoursView.swift` | Hours report, shift editing, CSV export |
| `PlowTimesView.swift` | Learned plow times, and the snowfall entry sheet |
| `RoutePlanner.swift`, `RouteView.swift` | Estimates, the snow curve, the multi-truck planner, and its screen |
| `LocationService.swift` | GPS watching, arrival timer, in-progress and done logic, restart watching |
| `LocationFixer.swift`, `RadiusFitter.swift` | Current-location pin, and shrinking overlapping circles |
| `SyncService.swift` | Cloud sync |
| `FirebaseSetup.swift` | Starts Firebase, and finds the signed-in person |
| `DataMaintenance.swift` | Gives older records the unique IDs sync needs |
| `PriorityHelpers.swift` | Priority switches and rows, and the job check-off actions |
| `Assets.xcassets`, `GoogleService-Info.plist` | App icon and Firebase settings file |

## How sync works

- Firestore path: `companies/{teamID}/` with `customers`, `properties`, `storms`, `records`, and `shifts`. Also `users/{uid}`, `joinCodes/{code}`, and `companies/{teamID}/members` and `private/settings` (the join code).
- Every item has a unique ID created on the phone, so phones can't create duplicates of each other's records.
- The app checks for changes every 15 seconds and when it goes to the background, and only sends items that changed. Drivers never send customers or properties. Deletes carry over. Firebase queues changes offline.
- Your location is never sent.

## Firebase setup (done)

Firebase project on the free Spark plan, Firestore (Standard, production mode), Authentication with **Email/Password** turned on, and the iOS app registered with the bundle ID above. The settings file is `SnowPlowApp/GoogleService-Info.plist`. Current database rules (Firestore, Rules tab):

```
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {

    function signedIn() {
      return request.auth != null;
    }

    function isMember(companyID) {
      return signedIn() && exists(/databases/$(database)/documents/companies/$(companyID)/members/$(request.auth.uid));
    }

    function isOwner(companyID) {
      return isMember(companyID)
        && get(/databases/$(database)/documents/companies/$(companyID)/members/$(request.auth.uid)).data.role == 'owner';
    }

    match /users/{userID} {
      allow read, write: if signedIn() && request.auth.uid == userID;
    }

    match /joinCodes/{code} {
      allow get: if signedIn();
      allow list: if false;
      allow create: if signedIn() && isOwner(request.resource.data.companyID);
      allow delete: if signedIn() && isOwner(resource.data.companyID);
    }

    match /companies/{companyID} {
      allow create: if signedIn() && request.resource.data.ownerUID == request.auth.uid;
      allow read: if isMember(companyID);
      allow update: if isOwner(companyID);

      match /members/{memberID} {
        allow read: if isMember(companyID);
        allow create: if signedIn() && request.auth.uid == memberID && (
          (request.resource.data.role == 'owner'
            && get(/databases/$(database)/documents/companies/$(companyID)).data.ownerUID == request.auth.uid)
          ||
          (request.resource.data.role == 'driver'
            && exists(/databases/$(database)/documents/joinCodes/$(request.resource.data.joinCode))
            && get(/databases/$(database)/documents/joinCodes/$(request.resource.data.joinCode)).data.companyID == companyID)
        );
        allow update: if isOwner(companyID);
        allow delete: if isOwner(companyID) || request.auth.uid == memberID;
      }

      match /private/{docID} {
        allow read, write: if isOwner(companyID);
      }

      match /customers/{docID} {
        allow read: if isMember(companyID);
        allow write: if isOwner(companyID);
      }

      match /properties/{docID} {
        allow read: if isMember(companyID);
        allow write: if isOwner(companyID);
      }

      match /storms/{docID} {
        allow read, write: if isMember(companyID);
      }

      match /records/{docID} {
        allow read, write: if isMember(companyID);
      }

      match /shifts/{docID} {
        allow read: if isMember(companyID);
        allow create: if isMember(companyID)
          && (isOwner(companyID) || request.resource.data.driverUID == request.auth.uid);
        allow update: if isMember(companyID)
          && (isOwner(companyID)
              || (resource.data.driverUID == request.auth.uid
                  && request.resource.data.driverUID == request.auth.uid));
        allow delete: if isOwner(companyID);
      }
    }
  }
}
```

## Known limits and not yet tested

- **Two phones syncing with each other is untested.** Only one phone has been used.
- **Restart-after-close is untested in real storms.** iOS decides when to wake an app and may not restart one that was swiped away.
- **Cost grows with history.** Every phone re-reads the whole history each time it starts syncing. This is cheap in dollars but will pass the free daily limit (50,000 reads) after a season or two for a crew of about 6. Planned fix: only sync the last 90 days. Check real usage in the Firebase console, Firestore Database, Usage.
- An edit made in the last 15 seconds before closing the app can be lost. Deleting the very last customer may not delete it in the cloud.
- Route ordering is chosen from straight-line distances. Road times only refine arrival times. Apple limits how fast road routes load, so a big route loads slowly. Apple's drive times don't know about snow.
- Email verification is enforced in the app only, not in the database rules.
- The TestFlight signing flow depends on Apple's automatic signing and can fail when leftover certificates exist (the workflow cleans these up, but that step is itself untested against Apple).
- The code is written without a local compiler. Build errors on GitHub are the main way problems show up.

## Before real customers go in

Right now the repository is public and contains the Firebase settings file. That is fine for test data. Before real customer names and addresses are stored: make the repository private (watch GitHub Mac minutes), add a privacy policy (the app uses location), and review the database rules.

## Ideas for later

Sync only the last 90 days; a customer backup and export button; property notes (gate codes, where to pile snow); tap-to-join invite links (needs a website and Universal Links); an owner web dashboard; an Android version (Kotlin, separate app, needs Google's background-location approval).

## Troubleshooting

- **A build goes red:** open the failed step and search the log for `error:`. Pasting over a file can leave extra lines at the bottom. Select all, delete, paste again, and check the last line is a single `}`.
- **"Waiting for a runner" or "job was not acquired":** GitHub Mac capacity. Start a fresh run (Run workflow). Re-run reuses the old file.
- **"Revoke certificate" or "No profiles" in TestFlight upload:** revoke Apple Development certificates in the developer portal, confirm the cleanup step is in `testflight.yml`, and start a fresh run.
- **"Cloud signing permission error":** the API key needs the Admin role.
- **"Missing or insufficient permissions" when syncing:** publish the rules above.
- **App icon rejected:** it must be 1024 x 1024, PNG, with no transparency.
- **App crashes after an update:** delete it and reinstall. Turn on sync and the data returns from the cloud.

## Working rules for this project

1. Build in small pieces and test each on a real phone.
2. Explain significant decisions before making them.
3. Never claim something works until it's been tested on a real phone.
4. Keep it simple and reliable. It's used while driving and working.
5. Keep this README up to date.

## Starting a new chat with Claude

Paste this README into the new chat and say what you want to do next. The README doesn't contain the code itself, so for changes to a file, paste that file's current contents from GitHub.
