# Getting into the stores

Check current requirements before starting: fees and rules change.

## Both
- [ ] Do a proper trademark search for "Zipplepop" ([USPTO](https://tmsearch.uspto.gov) and other countries you care about). So far only store listings, web results and domains have been checked.
- [ ] Confirm the app ID, `io.github.cgoulart35.zipplepop`. **It can never change after publishing.**
- [ ] Use [PRIVACY.md](../PRIVACY.md) as the privacy policy link, and declare "no data collected".
- [ ] Do not claim the app treats or helps ADHD or autism. Health claims bring extra review. "A fidget toy box" is safe.
- [ ] If listing it for children, read each store's extra rules for kids' apps first.

## Google Play
- [ ] Create a developer account (one-time fee and identity check).
- [ ] New personal accounts must run a closed test with a group of testers before going public. Start this early.
- [ ] Turn on Play App Signing and upload `Zipplepop-play-store.aab` from a release.

Play may sign its copy with a different key, in which case people must uninstall the GitHub version before installing from Play.

## App Store
- [ ] Join the Apple Developer Program (yearly fee). Nothing can be installed on an iPhone from here without it or a free Apple ID in Xcode.
- [ ] Install Xcode on the Mac. Its Simulator runs the app without owning an iPhone, though without vibration or motion sensors.
- [ ] Try it on a real iPhone through TestFlight. iOS builds are compiled by CI but have never been run.
- [ ] Add screen rotation and vibration strength to the iOS side. Sensor toys are locked upright there for now.
- [ ] Check that toy sounds mix with music and respect the silent switch.
- [ ] Remove the transparency channel from the 1024px icon, which the App Store rejects.
- [ ] Add signing and TestFlight upload to `release.yml`.
