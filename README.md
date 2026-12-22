<p align="center">
  <img src="assets/icon/icon.png" width="150" alt="Velocity Logo" />
</p>

# Velocity

**Velocity** is a modern, AI-powered desktop Git client built with Flutter. It streamlines your development workflow by integrating smart features like AI-generated commit messages, automated commits, and seamless GitHub synchronization into a beautiful, native desktop interface.

## 🚀 Features

* **🤖 AI-Powered Commit Messages**: Leverage Google's Gemini AI to automatically generate concise and descriptive commit messages. Configure **up to 5 API keys** for automatic rate-limit and timeout fallbacks!
* **🔄 Smart Automation**: Enjoy independent background services for **Auto-Commit** (AI generation) and **Auto-Push**, keeping your history granular and safe with complete control. Features a real-time push countdown timer for improved clarity.
* **🐙 GitHub Integration**: Seamlessly connect, clone, and manage your GitHub repositories directly from the app.
* **⌨️ Global Keyboard Shortcuts**: Speed up your workflow with customizable hotkeys for staging, committing, pushing, and a universal `Ctrl + ,` shortcut to instantly open Settings.
* **📊 Project Dashboard**: A centralized hub to manage all your local and remote projects with real-time status updates and **drag-and-drop reorderable tabs**.
* **👀 Real-time File Watching**: Automatically detects file changes and updates the UI instantly.
* **🖥️ Native Desktop Experience**: Built for performance and aesthetics on Windows (and macOS/Linux compatible).
* **💻 Integrated Terminal**: Execute custom Git commands without leaving the application.
* **🔔 Local Notifications**: Stay updated with non-intrusive desktop notifications for important events.

## 🛠️ Tech Stack

* **Framework**: [Flutter](https://flutter.dev/) (Dart)
* **State Management**: [Riverpod](https://riverpod.dev/)
* **AI Engine**: [Google Generative AI SDK](https://pub.dev/packages/google_generative_ai) (Gemini)
* **Git Operations**: `process_run` & Native Git CLI
* **UI Components**: Custom modern UI with `flutter_animate`, `flutter_svg`, and `google_fonts`.

## 🏁 Getting Started

### Prerequisites

* **Flutter SDK**: Ensure you have Flutter installed (`flutter doctor`).
* **Git**: Git must be installed and accessible in your system PATH.
* **Gemini API Key**: To use AI features, you'll need an API key from [Google AI Studio](https://aistudio.google.com/).

### Installation

1. **Clone the repository:**

    ```bash
    git clone https://github.com/Sohmteee/Velocity-src.git
    cd Velocity
    ```

2. **Install dependencies:**

    ```bash
    flutter pub get
    ```

3. **Run the application:**

    ```bash
    flutter run -d windows
    ```

    *(Or use `macos` / `linux` if you are on those platforms)*

## ⚙️ Configuration

### Setting up AI Features

1. Launch Velocity.
2. Navigate to **Settings** (Gear icon).
3. Enter your **Gemini API Key** in the designated field.
4. (Optional) Configure your GitHub Personal Access Token for private repo access.

## 🤝 Contributing

Contributions are welcome! Please read [CONTRIBUTING.md](CONTRIBUTING.md) first.

1. Fork the project
2. Create your feature branch (`git checkout -b feature/AmazingFeature`)
3. Commit your changes (`git commit -m 'Add some AmazingFeature'`)
4. Push to the branch (`git push origin feature/AmazingFeature`)
5. Open a Pull Request

## 📄 License

Licensed under the [Apache License 2.0](LICENSE) - you are free to use, modify and distribute this project, including commercially, provided the license and attribution notices are kept.

"Velocity" and the Velocity logo are trademarks of Sohmtee and are not covered by the license.
