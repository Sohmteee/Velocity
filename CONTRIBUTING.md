# Contributing to Velocity

Thanks for taking the time to contribute! This guide covers how to get the
project running and what to check before opening a pull request.

## Prerequisites

- Flutter SDK (Dart `^3.10.0`) - run `flutter doctor` to verify
- Git installed and available on your `PATH`
- Rust toolchain (only needed for the `rust/` workspace)
- Optional: a Gemini API key to exercise the AI features

## Setup

1. Fork and clone the repository:

   ```bash
   git clone https://github.com/<your-user>/Velocity-src.git
   cd Velocity-src
   ```

2. Install dependencies:

   ```bash
   flutter pub get
   ```

3. Create your local environment file and fill in your own credentials:

   ```bash
   cp .env.example .env
   ```

   Never commit `.env` or any real keys.

4. Run the app:

   ```bash
   flutter run -d windows
   ```

   Use `macos` or `linux` if you are on those platforms.

## Before opening a pull request

- Run the analyzer: `flutter analyze`
- Run the tests: `flutter test`
- Build the Rust workspace if you touched it: `cargo build --manifest-path rust/Cargo.toml`
- Keep pull requests focused - one feature or fix per PR
- Add or update tests for behavior changes
- Update `CHANGELOG.md` for user-visible changes

## Pull request process

1. Create a branch: `git checkout -b feature/AmazingFeature`
2. Commit with a clear message
3. Push and open a pull request describing the change and how you tested it
4. A maintainer will review it

## Code of Conduct

By participating you agree to follow [CODE_OF_CONDUCT.md](CODE_OF_CONDUCT.md).

## License

Velocity is licensed under the Apache License 2.0. By submitting a
contribution you agree that it is licensed under the same terms
(inbound = outbound); no separate CLA is required.
