# Security Policy

## Supported versions

The latest released version of Velocity receives security fixes. Older releases
may not be patched.

## Reporting a vulnerability

Please do **not** open a public issue for security problems.

Use GitHub's private vulnerability reporting: go to the **Security** tab of
[github.com/Sohmteee/Velocity-src](https://github.com/Sohmteee/Velocity-src) and
choose **Report a vulnerability**. If that is not available, contact the
maintainer through GitHub ([@Sohmteee](https://github.com/Sohmteee)) without
posting details publicly.

Please include:

- A description of the issue and its impact
- Steps to reproduce, or a proof of concept
- Affected version or commit

You will get an acknowledgement as soon as possible, and fixes are coordinated
with you before disclosure.

## Secrets and local configuration

Velocity reads credentials (GitHub OAuth, Flutterwave, Gemini API keys) from
local `.env` files or from the user's own settings. These files are ignored by
git. If you believe a credential has been committed to this repository, report
it privately using the process above rather than opening an issue.
