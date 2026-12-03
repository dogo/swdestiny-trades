fastlane documentation
----

# Installation

Make sure you have the latest version of the Xcode command line tools installed:

```sh
xcode-select --install
```

For _fastlane_ installation instructions, see [Installing _fastlane_](https://docs.fastlane.tools/#installing-fastlane)

# Available Actions

## iOS

### ios app_report

```sh
[bundle exec] fastlane ios app_report
```

Runs all the tests and retrieve code coverage using Slather

### ios beta

```sh
[bundle exec] fastlane ios beta
```

Submit a new Beta Build to Apple TestFlight

This will also make sure the signing profile is up to date

### ios release

```sh
[bundle exec] fastlane ios release
```

Deploy a new version to the App Store

### ios screenshots

```sh
[bundle exec] fastlane ios screenshots
```

Upload the App Store screenshots without a build or metadata

----

This README.md is auto-generated and will be re-generated every time [_fastlane_](https://fastlane.tools) is run.

More information about _fastlane_ can be found on [fastlane.tools](https://fastlane.tools).

The documentation of _fastlane_ can be found on [docs.fastlane.tools](https://docs.fastlane.tools).
