# Contributing

Bug reports and proposals go to GitHub Issues. Code and documentation changes go to pull requests.

## Before you open an issue

Search existing issues first. For a bug, include:

- OS and architecture
- `bunchou --version`
- The command you ran
- The manuscript or archive you used
- The stderr output

Do not open a public issue for a security problem. Follow [SECURITY.md](SECURITY.md).

## Development

Build, font, and verification notes are in [DEVELOPING.md](DEVELOPING.md). User-facing commands are in [README.md](README.md).

After a layout or PDF change, rebuild and typeset the README sample. After a README or CLI help change, run `tools/check_user_docs.sh`.

## Pull requests

Keep each pull request to one concern. Describe what changed and why. Say how you tested it.
