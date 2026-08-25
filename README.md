# shell-lint-ci

A small local CI helper for shell scripts. It reads `config/lint.yml`, runs `bash -n` on every `.sh` and `.bash` file it finds, and runs `shellcheck` when that tool is installed.

The script skips shellcheck cleanly on machines that do not have it, so the same command works on a laptop and in a fresh container.

## Run

```sh
bin/lint-shell
```

Use `bin/lint-shell --no-shellcheck` to check syntax only, or `--config path/to/lint.yml` to point at another config.

Tests:

```sh
tests/run_tests.sh
```
